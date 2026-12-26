#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bucket=${1:?Usage: scripts/configure-backends.sh STATE_BUCKET [REGION]}
region=${2:-ap-southeast-1}
[[ "$bucket" =~ ^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$ ]] || { echo "Invalid bucket name"; exit 1; }
[[ "$region" =~ ^[a-z0-9-]+$ ]] || { echo "Invalid region"; exit 1; }
for stage in part1-single-ec2 part2-dual-ec2 part3-ecr part3-ecs; do
  conf="infra/$stage/backend.tfbackend"
  if [[ -e "$conf" ]]; then
    echo "Keeping existing $conf; review it before init."
    continue
  fi
  cat > "$conf" <<CONF
bucket       = "$bucket"
key          = "$stage/terraform.tfstate"
region       = "$region"
encrypt      = true
use_lockfile = true
CONF
  echo "Wrote $conf"
done
echo "No infrastructure provisioned. Run terraform init in your chosen stage."
