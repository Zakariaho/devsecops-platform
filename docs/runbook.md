# Runbook

Region is `eu-north-1`. Resource names follow `notes-api-<env>`. The examples use `dev`; swap in `prod` as needed.

## A check failed

Open the failed job and read the **gate** step. Fix first; ignore only with a written reason.

| Job | Usual fix | If it is a false positive or accepted risk |
| --- | --- | --- |
| `test` | Reproduce with `cd app && pytest` | Not applicable |
| `secrets` | **Rotate the secret first**, then remove it | Add the finding's fingerprint to `.gitleaksignore` |
| `sast` | Change the code | `# nosemgrep: <rule-id>` with a reason |
| `dependencies` | Raise the version in `app/requirements.txt` | Add the CVE to `.trivyignore` with a reason |
| `container` | Re-run to pick up OS patches, or update the base image | Add the CVE to `.trivyignore` with a reason |
| `iac` | Run `terraform fmt -recursive infra`, or fix the resource | `#trivy:ignore:<ID>` above the resource, with a reason |

Deleting a leaked secret from the latest commit does not remove it from history. Treat it as public.

## A deploy failed

```bash
aws ecs describe-services --region eu-north-1 \
  --cluster notes-api-dev-cluster --services notes-api-dev-svc \
  --query 'services[0].events[:10].message'
aws logs tail /ecs/notes-api-dev --since 30m --region eu-north-1
```

| What you see | Meaning | Action |
| --- | --- | --- |
| `Rollback detected` in Verify | ECS is running an older image | Read the logs of the failed task, fix forward |
| `ResourceNotFoundException` for the secret | The secret has no value yet | Check the secret, then force a new deployment |
| `AccessDenied` | A role is missing a permission | Check the execution role |
| `Not authorized to perform sts:AssumeRoleWithWebIdentity` | Token subject does not match the trust policy | Check the branch or environment, and the repository IDs given to bootstrap |
| `Error acquiring the state lock` | Another run holds it, or one was cancelled | Confirm nothing is running, then `terraform force-unlock <ID>` |

Force a new deployment:

```bash
aws ecs update-service --region eu-north-1 --force-new-deployment \
  --cluster notes-api-dev-cluster --service notes-api-dev-svc
```

## Roll back a bad release

**Preferred: revert.** Revert the commit through a PR. The pipeline builds, scans and deploys it like any other change.

**Urgent: redeploy an older image** from your machine. ECR keeps the newest 20.

```bash
export TF_VAR_alert_email=you@example.com
terraform -chdir=infra/envs/prod init
terraform -chdir=infra/envs/prod apply -var="image_tag=<good-commit-sha>"
```

- Always pass `image_tag`. Without it, Terraform uses `bootstrap`, which is not a real image.
- Still revert in git, or the next pipeline run redeploys the bad code.
- Task definitions are kept (`skip_destroy`), but those replaced before 30 December 2026 may be inactive. Prefer the two methods above, which keep Terraform and git in step.
- There are no database migrations. A release that changed the schema needs a manual plan.

## An alarm fired

| Alarm | Triggers when | First check |
| --- | --- | --- |
| `notes-api-<env>-no-healthy-tasks` | No healthy target for 3 minutes | Service events, then roll back if a deploy just happened |
| `notes-api-<env>-5xx-rate` | Over 5% 5xx for two 5-minute periods | Application logs |
| `notes-api-<env>-unhandled-exceptions` | Any unhandled exception in 5 minutes | Search the logs for `Exception in ASGI application` |
| `notes-api-<env>-p95-latency` | p95 over 1 second for two 5-minute periods | Dashboard, then RDS CPU and connections |

To test the alert path:

```bash
aws cloudwatch set-alarm-state --region eu-north-1 \
  --alarm-name notes-api-dev-5xx-rate --state-value ALARM --state-reason "testing"
```

## Suspected compromise

1. Disable the `ci` workflow in GitHub Actions.
2. Remove the trust policy from `notes-api-gha-deploy`, and revoke active sessions in IAM.
3. Check CloudTrail for what those roles did, including new IAM users, roles or policies.
4. Rotate the database password and redeploy.

## Teardown

Run from your machine. Pass the image currently running so the apply does not change it.

```bash
export TF_VAR_alert_email=you@example.com

# dev
terraform -chdir=infra/envs/dev destroy

# prod: lift the protections, then destroy
terraform -chdir=infra/envs/prod apply -var="protect=false" -var="image_tag=<running-sha>"
terraform -chdir=infra/envs/prod destroy -var="protect=false" -var="image_tag=<running-sha>"
```

- `prod` leaves a snapshot named `notes-api-prod-db-final`. Delete it if unwanted; a second teardown fails while it exists.
- The `prod` secret is held for 7 days, so recreating `prod` within that time fails on the secret name.
- The state bucket has `prevent_destroy` and stays.
