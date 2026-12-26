#!/usr/bin/env bash
# Verify the UI and an actual round-trip through Flask. Run against your own demo only.
set -euo pipefail
base=${1:?Usage: scripts/smoke-test.sh FRONTEND_URL [BACKEND_URL]}
base=${base%/}
backend=${2:-}
request() { curl --silent --show-error --fail --connect-timeout 5 --max-time 15 "$@"; }
json_assert() { python3 -c "$1"; }
echo "UI"
request "$base/" | grep -q 'Cloud Tasks'
echo "Express health"
request "$base/api/health" | json_assert 'import json,sys; d=json.load(sys.stdin); assert d["status"]=="healthy" and d["service"]=="express-frontend"'
echo "Flask through Express"
request "$base/api/backend-health" | json_assert 'import json,sys; d=json.load(sys.stdin); assert d["service"]=="flask-backend" and d["status"]=="healthy"'
if [[ -n "$backend" ]]; then
  echo "Direct Flask"
  request "${backend%/}/api/health" | json_assert 'import json,sys; assert json.load(sys.stdin)["service"]=="flask-backend"'
fi
task_id=""
cleanup() { if [[ -n "$task_id" ]]; then request -X DELETE "$base/api/tasks/$task_id" >/dev/null || true; fi; }
trap cleanup EXIT
task_id=$(request -X POST "$base/api/tasks" -H 'Content-Type: application/json' -d '{"title":"Automated deployment smoke test"}' | json_assert 'import json,sys; print(json.load(sys.stdin)["id"])')
request "$base/api/tasks/$task_id" | json_assert 'import json,sys; assert json.load(sys.stdin)["title"]=="Automated deployment smoke test"'
request -X PUT "$base/api/tasks/$task_id" -H 'Content-Type: application/json' -d '{"completed":true}' | json_assert 'import json,sys; assert json.load(sys.stdin)["completed"] is True'
request -X DELETE "$base/api/tasks/$task_id" >/dev/null
task_id=""
echo "PASS: UI, Express, Flask, create/read/update/delete."
