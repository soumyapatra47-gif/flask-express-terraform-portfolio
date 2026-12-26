#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
terraform fmt -check -recursive infra
for stage in bootstrap part1-single-ec2 part2-dual-ec2 part3-ecr part3-ecs; do
  echo "Validating $stage"
  terraform -chdir="infra/$stage" init -backend=false -input=false
  terraform -chdir="infra/$stage" validate
done
