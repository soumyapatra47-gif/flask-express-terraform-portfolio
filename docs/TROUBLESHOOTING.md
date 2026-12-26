# Troubleshooting and safe cleanup

| Symptom | Check |
|---|---|
| `AccessDeniedException` with explicit SCP denial | Ask AWS Organizations admin for authorized access. An IAM allow cannot override an SCP deny. Do not use root to work around it. |
| ECR `no basic auth credentials` | Use the ECR registry from the Terraform output, same region/profile, and the login command in `scripts/ecr-push.sh`. ECR tokens expire. |
| ECR immutable tag already exists | Use a new version tag for both builds, or push only the missing image. Do not overwrite an existing tag. |
| Terraform S3 initialization fails | Confirm bucket name/region, state and lock object permissions, state backend config, and active AWS identity. The state bucket must already exist. |
| State lock held | Check if another Terraform process is running. Do not force-unlock unless you've verified it is your stale lock. |
| AMI not found | Check region availability and Canonical Ubuntu 24.04 image filters. If your AWS lab limits AMIs, request an approved Ubuntu amd64 image. |
| EC2 ports time out | Wait for cloud-init, confirm EC2 status checks, public IP, route table, security group and your current public CIDR. |
| Express healthy but Flask unavailable | Check `FLASK_API_URL` (not BACKEND_URL), Flask service on port 5000, SG reference and private IP/DNS. |
| ECS cannot pull image | Check image tag/digest/architecture, ECR permissions, task execution role, task network outbound connectivity and service events. |
| ALB target unhealthy | Verify target type IP, container ports 3000/5000, SG source, target health and `/api/health`. |
| ALB serves UI but API returns 503 | Check backend target and Cloud Map private DNS; Flask must be running. |
| Destroy cannot delete ECR | Repositories intentionally retain images by default. If you authorize deletion, use the explicit force-delete flag in README. |

## EC2 inspection

If you supplied an existing key pair, connect with `ssh -i /path/to/key.pem ubuntu@PUBLIC_IP`. No SSH access is enabled otherwise.

```bash
sudo cloud-init status --long
sudo tail -n 100 /var/log/cloud-init-output.log
sudo systemctl status flask-backend
sudo journalctl -u flask-backend -n 100 --no-pager
sudo systemctl status express-frontend
sudo journalctl -u express-frontend -n 100 --no-pager
curl -fsS http://127.0.0.1:5000/api/health  # On backend or single instance
curl -fsS http://127.0.0.1:3000/api/backend-health # On frontend or single instance
```

The frontend initially may start before Flask is ready; requests retry when refreshed. Changes to EC2 user data replace the instance, intentionally avoiding stale configuration. Capture evidence before replacement.

## ECS inspection

```bash
CLUSTER=$(terraform -chdir=infra/part3-ecs output -raw cluster_name)
aws ecs describe-services --cluster "$CLUSTER" --services flask-backend express-frontend
aws ecs list-tasks --cluster "$CLUSTER" --desired-status STOPPED
aws logs tail "/ecs/$CLUSTER/flask-backend" --since 10m
aws logs tail "/ecs/$CLUSTER/express-frontend" --since 10m
```

Use the stopped task ARN with `aws ecs describe-tasks --cluster "$CLUSTER" --tasks TASK_ARN` to read the reason.

## Verify teardown

After the relevant destroy commands finish, review the Terraform state list for each deployed root and check EC2, ECS, ALB, ECR, public IPv4 and CloudWatch in the selected region. Retained ECR images and the state bucket are intentional if you selected the non-destructive defaults. Do not use global bulk-delete commands.

If retiring the project completely, first confirm all dependent states contain no live resources, then securely retain any required state history. The S3 bootstrap bucket uses `prevent_destroy` and `force_destroy=false`; review and explicitly remove protection from the configuration only when you intend permanent retirement. Versioned objects and delete markers must be intentionally removed before an S3 bucket can be deleted. Never delete unrelated buckets, and do not destroy state while resources remain. Follow your AWS account's retention and security policy.
