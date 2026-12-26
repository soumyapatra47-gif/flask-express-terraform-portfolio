# Assignment evidence checklist

Use real output or screenshots from your own AWS account; omit account IDs, keys, IPs if sensitive, and state contents from public GitHub. This repo does not claim AWS resources have already been provisioned.

## Local application
- [ ] Flask and Express unit tests succeed.
- [ ] Docker Compose builds two images and shows healthy services.
- [ ] Cloud Tasks UI, backend health, create/update/delete smoke test passes.

## Part 1 — Single EC2
- [ ] Terraform format/validate and reviewed plan.
- [ ] Terraform apply completes.
- [ ] One EC2 instance, VPC/security group and connected UI.
- [ ] Both direct health checks and proxied CRUD succeed.
- [ ] Cleanup confirmed.

## Part 2 — Separate EC2
- [ ] Terraform format/validate and reviewed plan.
- [ ] Two EC2 instances in two subnets; route table/internet gateway.
- [ ] Frontend SG and backend SG source reference plus authorized CIDR.
- [ ] Frontend connects to Flask private IP and direct endpoint is reachable from approved CIDR.
- [ ] Smoke test/cleanup confirmed.

## Part 3 — ECR/ECS
- [ ] Two ECR repositories, immutable tags and image digests.
- [ ] VPC, two subnets, route table and security groups.
- [ ] ECS cluster, two services and running task counts.
- [ ] ALB listeners, both target group health results.
- [ ] Frontend URL and proxied CRUD.
- [ ] Direct backend via ALB `/api/info`.
- [ ] CloudWatch logs for each service.
- [ ] Cleanup of ECS and optional ECR removal verified.

## State and automation
- [ ] S3 versioning, encryption and blocked public access.
- [ ] Distinct state keys; native S3 lockfile.
- [ ] GitHub Actions CI passes.
- [ ] README architecture diagrams and actual results updated.

## Suggested CV bullet (only after deployment is verified)
"Implemented a reusable Terraform AWS deployment for Flask and Express across single EC2, split EC2, and ECS Fargate architectures; configured VPC networking, ECR, ALB, private DNS and S3 state locking with automated validation and smoke tests."
