# Cloud DevSecOps Platform

A small notes API, and the pipeline that tests, scans and ships it to AWS. The app is deliberately simple. The project is about everything around it: security gates in CI, infrastructure as code, keyless deployment and alerting.

**Stack:** FastAPI · PostgreSQL (RDS) · Docker · GitHub Actions · Terraform · ECS Fargate · CloudWatch · Gitleaks · Semgrep · Trivy

**Docs:** [Threat model](docs/threat-model.md) · [Runbook](docs/runbook.md)

## Architecture

```mermaid
flowchart LR
    user([Internet]) -->|HTTP :80| alb
    subgraph vpc["VPC, 2 Availability Zones (one per environment)"]
        subgraph public["Public subnets"]
            alb[Load balancer]
            nat[NAT gateway]
        end
        subgraph private["Private subnets"]
            task[Fargate tasks<br/>notes API]
        end
        subgraph isolated["Isolated subnets, no internet route"]
            db[(RDS PostgreSQL)]
        end
    end
    alb -->|:8000| task
    task -->|:5432| db
    task -->|:443| nat
    nat --> aws[ECR · Secrets Manager · CloudWatch Logs]
    alb -. metrics .-> cw[CloudWatch alarms<br/>and dashboard]
    cw --> sns[SNS] --> mail([Email])
```

## Pipeline

```mermaid
flowchart LR
    pr([PR or push to main]) --> gates
    subgraph gates["Gates, run in parallel"]
        t[test]
        s[secrets]
        sa[sast]
        d[dependencies]
        c[container]
        i[iac]
    end
    gates -->|main only, all pass| dev[deploy-dev<br/>build, scan, push, apply, verify]
    dev --> ok{Approval<br/>prod environment}
    ok --> prod[deploy-prod<br/>promote same image, apply, verify]
```

| Job | Tool | Fails the build on | Reported only |
| --- | --- | --- | --- |
| `test` | pytest | Any failing test | |
| `secrets` | Gitleaks | Any secret in the commits being pushed or proposed | |
| `sast` | Semgrep (`p/ci`, `p/python`) | `ERROR` findings | Lower severities |
| `dependencies` | Trivy filesystem scan | Fixable HIGH or CRITICAL | MEDIUM |
| `container` | Trivy image scan | Fixable HIGH or CRITICAL | MEDIUM |
| `iac` | `terraform fmt`, `validate`, Trivy config | Format or validation errors, HIGH or CRITICAL | MEDIUM |

Reports from Semgrep and Trivy are uploaded as SARIF to GitHub Code Scanning.

**Failure policy.** The gates block what is serious and can be acted on. Vulnerabilities with no released fix are ignored, because blocking on them stops all delivery without making anything safer. The cost is that they are also left out of the reports.

## Security controls

- **No long-lived AWS keys.** GitHub Actions gets short-lived credentials through OIDC. A single deploy role trusts only `main` and the `dev` and `prod` environments, and pull requests get no AWS access.
- **Pinned supply chain.** Third-party actions are pinned to full commit SHAs, and Dependabot proposes updates.
- **Least-privilege workflow tokens.** The workflow starts with `permissions: {}` and each job asks for what it needs.
- **Scan what you ship.** `deploy-dev` scans the image it is about to push, and `prod` receives that image copied from `dev`, not a rebuild.
- **Immutable image tags**, tagged with the git commit SHA.
- **Hardened container.** Multi-stage build, non-root user, read-only root filesystem.
- **Network isolation.** The tasks have no public IP. The database has no internet route and accepts connections only from the app's security group.
- **Secrets.** The database URL lives in Secrets Manager. The execution role can read that one secret, and the app's task role has no permissions at all.
- **Safe deploys.** ECS deployment circuit breaker with rollback, plus a check that the running image is the commit just deployed. [Tested with a broken release](#a-bad-release-is-rolled-back).
- **Limited IAM for the pipeline.** The deploy role cannot change the GitHub roles, and roles it creates are capped by a permissions boundary.

Known gaps are listed in the [threat model](docs/threat-model.md#open-risks-in-priority-order).

## Evidence

### Gated delivery

All six checks are required to merge into `main`:

![Required status checks](docs/img/branch-protection.png)

A run on `main`: six gates, then `dev`, then `prod` after approval.

![Successful pipeline run with prod approval](docs/img/pipeline-run.png)

`prod` requires a reviewer and only deploys from `main`:

![prod environment rules](docs/img/prod-environment.png)

### A misconfiguration is caught

I set `publicly_accessible = true` on the database and opened a draft PR.

![The change](docs/img/iac-bad-change.png)

The `iac` job failed while the other checks passed:

![iac check failing on the pull request](docs/img/iac-gate-fails.png)

![Trivy rule AWS-0180 in the job log](docs/img/iac-gate-log.png)

### Triaging the first IaC scan

| ID | Where | Verdict | Why |
| --- | --- | --- | --- |
| AWS-0054 (CRITICAL) | Load balancer listens on port 80 | Accept | No domain or ACM certificate yet |
| AWS-0053 (HIGH) | Load balancer is internet-facing | Accept | It is the public entry point by design |
| AWS-0104 (CRITICAL) | App egress on 443 to `0.0.0.0/0` | Accept | Tasks reach ECR, CloudWatch and Secrets Manager through the NAT. VPC endpoints would remove this |
| AWS-0132 (HIGH) | State bucket uses SSE-S3, not a KMS key | Accept | Bucket is encrypted, versioned and private |

Each accepted finding is ignored inline, next to the resource, with its reason.

| Before | After documented ignores |
| --- | --- |
| ![Four findings](docs/img/trivy-iac-before.png) | ![No findings](docs/img/trivy-iac-after.png) |

### OIDC trust works, and refuses what it should

I tested this with a temporary workflow that runs `aws sts get-caller-identity`.

| Test | Result |
| --- | --- |
| Pull request assumes the plan role (role since removed) | ✅ [screenshot](docs/img/oidc-plan-role.png) |
| `main` assumes the deploy role | ✅ [screenshot](docs/img/oidc-deploy-role.png) |
| A feature branch asks for the deploy role | ❌ Refused, [screenshot](docs/img/oidc-branch-denied.png) |
| A pull request asks for the deploy role | ❌ Refused, [screenshot](docs/img/oidc-pr-denied.png) |

![Feature branch refused](docs/img/oidc-branch-denied.png)

### A bad release is rolled back

On 30 December 2026 I merged a change that passes all six gates but crashes on startup in AWS.

Before the test, `dev` was healthy on task definition `notes-api-dev:7`:

![Healthy baseline](docs/img/rollback-baseline.png)

`deploy-dev` failed at Verify, and `deploy-prod` was skipped:

![Verify fails and prod is skipped](docs/img/rollback-verify-failed.png)

The log shows `Rollback detected`, and the service is back on `notes-api-dev:7`:

![Rollback detected](docs/img/rollback-detected.png)

### Deployed, and data survives a redeploy

![Health check and first note](docs/img/first-deploy.png)

After forcing a new deployment, the note is still there, so it lives in RDS and not in the container:

![Note still present](docs/img/data-persists.png)

### Alerts reach a human

I forced the 5xx alarm into `ALARM` state:

![Forcing the alarm](docs/img/alarm-trigger.png)

![Alarm email](docs/img/alarm-email.png)

It returned to `OK` on the next evaluation, and that sent an email too ([screenshot](docs/img/alarm-ok-email.png)).

![CloudWatch dashboard](docs/img/dashboard.png)

## A problem I solved: ECS started before the secret had a value

**Symptom.** After enabling the service, no task reached `RUNNING`:

```
ResourceInitializationError: unable to pull secrets or registry auth ...
ResourceNotFoundException: Secrets Manager can't find the specified
secret value for staging label: AWSCURRENT.
```

**What I ruled out.** IAM was the obvious suspect, but the error was `ResourceNotFoundException`, not `AccessDenied`. A missing value and a missing permission look different, so I left the role alone.

**Diagnosis.** `aws secretsmanager list-secret-version-ids` showed an `AWSCURRENT` version, created *after* the ECS failure.

**Root cause.** The value contains the database address, so it is only written once RDS exists, which takes 5 to 10 minutes. The ECS module referenced only the ARN of the empty secret. Terraform orders resources by references, so it created the service while RDS was still building. The circuit breaker marked the deployment failed and did not retry.

**Fix.** Redeploy with `--force-new-deployment` to recover. Then export the ARN from the secret *version*, so the service cannot be created before the value exists:

```hcl
output "database_url_secret_arn" {
  value = aws_secretsmanager_secret_version.database_url.secret_arn
}
```

**Lesson.** Reference the attribute that proves a dependency is ready, not just one that proves it exists.

## Run it locally

```bash
cp .env.example .env      # then set POSTGRES_PASSWORD
docker compose up --build
curl http://127.0.0.1:8000/health
curl -X POST http://127.0.0.1:8000/notes -H 'Content-Type: application/json' -d '{"title":"hello"}'
```

Tests:

```bash
pip install -r app/requirements-dev.txt
cd app && pytest
```

## Deploy it to your own AWS account

This creates billable resources (NAT gateways, load balancers and RDS; `prod` is Multi-AZ). See [teardown](docs/runbook.md#teardown).

1. **Change the account-specific names.** Set your state bucket name (`notes-api-tfstate-<account-id>`) in `infra/envs/dev/backend.tf` and `infra/envs/prod/backend.tf`.
2. **Bootstrap** the state bucket and OIDC roles, once, from your machine. The repository value must match the subject in GitHub's OIDC token. Newer repositories use `owner@ownerId/repo@repoId`; get the IDs with `gh api repos/OWNER/REPO --jq '.owner.id, .id'`.
   ```bash
   terraform -chdir=infra/bootstrap init
   terraform -chdir=infra/bootstrap apply -var="github_repository=OWNER@OWNER_ID/REPO@REPO_ID"
   ```
3. **Create the image repositories first**, because the pipeline pushes before it applies:
   ```bash
   export TF_VAR_alert_email=you@example.com
   for env in dev prod; do
     terraform -chdir=infra/envs/$env init
     terraform -chdir=infra/envs/$env apply -target=module.ecr
   done
   ```
4. **Configure GitHub.**
   - Variables: `AWS_DEPLOY_ROLE_ARN`, `AWS_REGION` (`eu-north-1`)
   - Secret: `ALERT_EMAIL`
   - Environments: `dev` and `prod`, both limited to the `main` branch, with required reviewers on `prod`
   - Branch protection on `main`: require a PR and all six gate jobs
5. **Push to `main`**, then confirm the SNS subscription emails.

## Repository layout

```
app/                  FastAPI service and tests
ci/                   Pipeline tool versions and deploy verification
docker/               Dockerfile
infra/bootstrap/      State bucket, GitHub OIDC roles
infra/modules/        network, ecr, database, ecs, monitoring
infra/envs/{dev,prod} One state file per environment
docs/                 Threat model, runbook, screenshots
.github/              CI/CD workflow, Dependabot
```

## Limitations

GuardDuty and Security Hub are written but disabled (`infra/bootstrap/security.tf.disabled`). This AWS account's service control policy explicitly denied Security Hub, which IAM changes cannot override, and GuardDuty was switched off with it. There is therefore **no runtime threat detection** in this deployment.
