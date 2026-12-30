# Threat model

Scope: the path from a commit to a running container, and the running service. Controls listed here are ones present in this repository. Some controls are GitHub settings that the code cannot prove. Those confirmed by screenshot are in the [README](../README.md#gated-delivery). The `dev` branch restriction was confirmed with the GitHub CLI on 30 December 2026. The rest are marked **verify**.

## What is worth protecting

- The AWS account, reached through the deploy role
- The notes in RDS and the database password
- Terraform state, which contains that password in plain text
- The integrity of the image that runs in `prod`

## Trust boundaries

1. Contributor → GitHub repository
2. GitHub Actions runner → AWS (OIDC)
3. Internet → load balancer
4. App tasks → database

## Threats by stage

| Stage | What could go wrong | Control | What is left |
| --- | --- | --- | --- |
| Source | A secret is committed | Gitleaks on PRs and pushes; `.gitignore` covers `.env`, state and tfvars | CI finds it after it has been pushed, so it must be rotated. CI does not rescan old history |
| Source | Unreviewed or failing code reaches `main` | All six gates are required checks on `main`; deploy jobs also depend on them | Pull request rule not evidenced (**verify**) |
| Code | Vulnerable code such as injection | Semgrep; SQLAlchemy ORM, no hand-built SQL | Only `ERROR` findings block |
| Dependencies | Known-vulnerable or compromised package | Pinned versions, Trivy, Dependabot | No hash pinning. A malicious release with no advisory passes. Test tools are installed in the production image |
| CI | A third-party action is hijacked | Actions pinned to commit SHAs; minimal token permissions | Scanner and Terraform binaries are still downloaded at run time |
| Build | Secrets or junk baked into the image | Multi-stage build, `Dockerfile.dockerignore` | Base image is referenced by tag, not digest |
| Registry | An image is swapped after scanning | Immutable tags, scan on push | Images are not signed. The deploy role can delete and re-push |
| AWS access | Stolen cloud credentials | OIDC short-lived credentials, exact-match trust conditions | The deploy role is still broad, see open risk 1 |
| Infrastructure | Public database, open security group | Trivy config gate, inline documented exceptions | Changes made by hand in the console are not detected |
| Deploy | A bad release goes live | Tests, approval on `prod`, health checks, circuit breaker, image check | No reviewed `terraform plan`: the approver does not see the changes. Self-approval and admin bypass are allowed, so this is not a two-person control |
| Network | Traffic is read or altered in transit | None | HTTP only, see accepted risks |
| Application | Anyone reads or writes data, or sends input that crashes a request | Length and character limits on note fields | No authentication or rate limit, see accepted risks |
| Container | Container escape or tampering | Non-root, read-only filesystem, Fargate isolation, task role with no permissions | Outbound 443 to any address would allow data to leave |
| Database | Direct access or data loss | Isolated subnets, security group, encryption, `prod` Multi-AZ and deletion protection | Backups kept for 1 day only |
| Detection | An attack goes unnoticed | Availability and error alarms, VPC flow logs | No GuardDuty or Security Hub; nobody is alerted from flow logs |

## Open risks, in priority order

| # | Risk | Why it matters | Fix |
| --- | --- | --- | --- |
| 1 | The deploy role is still very broad (reduced, not closed) | It can no longer change the GitHub roles, and roles it creates are capped by a permissions boundary. It still has `PowerUserAccess`, so it can read or destroy most resources, including the database secret, and could misuse existing higher-privilege roles or compute | Replace `PowerUserAccess` with a scoped policy, and use a separate deploy role per environment |
| 2 | Rollback may not work as expected | Terraform deregisters the old task definition when it creates a new one, and ECS cannot update a service to an inactive revision. Automatic rollback has not been tested here | Set `skip_destroy = true` on the task definition, then deploy a broken image on purpose to prove rollback |

## Closed risks

| Risk | How it was closed |
| --- | --- |
| The deploy role could make itself an administrator | IAM actions on the GitHub roles are denied, and new or changed role permissions require a permissions boundary |
| A feature branch could reach the deploy role through the `dev` environment | `dev` and `prod` only deploy from `main` |
| A pull request could read Terraform state | The unused plan role was deleted |
| A title or body over the column limit returned a 500 | The request model enforces the database limits and rejects NUL characters |

## Accepted risks

The API has no authentication or rate limit and uses HTTP. Accepted for a demo that holds no real data. It runs only while being demonstrated and is destroyed afterwards.
HTTP.

The four IaC exceptions (HTTP listener, public load balancer, outbound 443, SSE-S3 on the state bucket) are explained in the [README](../README.md#triaging-the-first-iac-scan). A single NAT gateway per environment is accepted for cost: losing its Availability Zone cuts outbound access for both zones.
