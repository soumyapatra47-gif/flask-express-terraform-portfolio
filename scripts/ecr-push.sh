#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tag=${1:?Usage: scripts/ecr-push.sh IMAGE_TAG}
[[ "$tag" =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$ ]] || { echo "Invalid Docker tag"; exit 1; }
root=infra/part3-ecr
region=$(terraform -chdir="$root" output -raw region)
backend=$(terraform -chdir="$root" output -raw backend_repository_url)
frontend=$(terraform -chdir="$root" output -raw frontend_repository_url)
registry=${backend%%/*}
aws sts get-caller-identity --output json
aws ecr get-login-password --region "$region" | docker login --username AWS --password-stdin "$registry"
docker buildx build --platform linux/amd64 --tag "$backend:$tag" --push ./application/backend
docker buildx build --platform linux/amd64 --tag "$frontend:$tag" --push ./application/frontend
printf 'Pushed immutable images:\n%s:%s\n%s:%s\n' "$backend" "$tag" "$frontend" "$tag"
