#!/usr/bin/env bash
set -euo pipefail
ENV="$1"
TF="infra/envs/$ENV"
CLUSTER=$(terraform -chdir="$TF" output -raw cluster_name)
SERVICE=$(terraform -chdir="$TF" output -raw service_name)
URL=$(terraform -chdir="$TF" output -raw alb_dns_name)

aws ecs wait services-stable --cluster "$CLUSTER" --services "$SERVICE"

TASK_DEF=$(aws ecs describe-services --cluster "$CLUSTER" --services "$SERVICE" \
  --query 'services[0].deployments[?status==`PRIMARY`].taskDefinition' --output text)
IMAGE=$(aws ecs describe-task-definition --task-definition "$TASK_DEF" \
  --query 'taskDefinition.containerDefinitions[0].image' --output text)

if [[ "$IMAGE" != *":$GITHUB_SHA" ]]; then
  echo "Rollback detected: running $IMAGE"
  exit 1
fi

curl --fail --retry 10 --retry-delay 6 --retry-all-errors "http://$URL/health"