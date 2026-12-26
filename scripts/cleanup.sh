#!/usr/bin/env bash
# Interactive terraform destroy; never deletes the state bucket.
set -euo pipefail
cd "$(dirname "$0")/.."
stage=${1:?Usage: scripts/cleanup.sh part1|part2|part3 [--delete-images]}
case "$stage" in
  part1) terraform -chdir=infra/part1-single-ec2 destroy ;;
  part2) terraform -chdir=infra/part2-dual-ec2 destroy ;;
  part3)
    terraform -chdir=infra/part3-ecs destroy
    if [[ "${2:-}" == "--delete-images" ]]; then
      echo "Terraform will request confirmation to delete ECR repositories and their images."
      terraform -chdir=infra/part3-ecr destroy -var='force_delete_images=true'
    else
      echo "ECR repositories and images were left intact. To delete them explicitly:"
      echo "terraform -chdir=infra/part3-ecr destroy -var='force_delete_images=true'"
    fi ;;
  *) echo "Invalid stage: $stage"; exit 1 ;;
esac
