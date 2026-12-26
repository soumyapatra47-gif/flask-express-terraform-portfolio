# Cloud Tasks — Flask + Express on AWS with Terraform

A practical DevOps portfolio project implementing the same full-stack application with three AWS architectures. It covers infrastructure as code, remote state, EC2 bootstrap, containerization, ECR, ECS Fargate, service discovery, an Application Load Balancer, security groups, testing, and cleanup.

**Portfolio owner:** Soumya Patra  
**Default AWS region:** ap-southeast-1 (Singapore)  
**Status:** Source code and local testing; AWS deployment must be performed and evidenced in your own authorized account.

## 1. Architecture

### Part 1 — Both apps on one EC2 instance

```mermaid
flowchart LR
  U[Browser] -->|TCP 3000| E[Express on EC2]
  U -->|TCP 5000 restricted CIDR| F[Flask on same EC2]
  E -->|127.0.0.1:5000| F
```

### Part 2 — Two EC2 instances

```mermaid
flowchart LR
  U[Browser] -->|TCP 3000| E[Express EC2]
  U -->|TCP 5000 restricted CIDR| F[Flask EC2]
  subgraph VPC
    E -->|private IP + SG reference| F
  end
```

### Part 3 — ECR + ECS Fargate

```mermaid
flowchart LR
  U[Browser] -->|HTTP 80| ALB[Public ALB]
  ALB -->|Default:3000| E[Express Fargate]
  ALB -->|/api/info:5000| F[Flask Fargate]
  E -->|Cloud Map private DNS:5000| F
  R[(ECR)] -. pulls images .-> E
  R -. pulls images .-> F
  E -. logs .-> C[CloudWatch Logs]
  F -. logs .-> C
```

The two ECS services have separate target groups and task security groups. The ALB exposes the UI and one direct backend information route; the rest of the API is proxied by Express. Tasks receive public IPs **only for outgoing downloads and API access**; their security groups admit application traffic only from the ALB or the frontend. This is a cost-conscious lab design that avoids NAT gateways, not a recommended production architecture.

## 2. Repository layout

```text
application/
  backend/                 Flask API, requirements, Dockerfile, unit tests
  frontend/                Express proxy, UI, npm lockfile, Dockerfile, tests
infra/
  bootstrap/               Protected S3 Terraform state bucket
  part1-single-ec2/         One EC2 instance
  part2-dual-ec2/           Two EC2 instances with VPC networking
  part3-ecr/               Two ECR repositories
  part3-ecs/               VPC, ALB, ECS, IAM, discovery and logging
  modules/network/         Reusable VPC, subnets and routing
  modules/ec2-app/         Reusable cloud-init + systemd EC2 module
scripts/                   State setup, ECR push, validation, smoke test, cleanup
docs/                      Evidence checklist, troubleshooting, design notes
.github/workflows/ci.yml   Application, Terraform and integration CI
compose.yaml               Local two-container environment
```

## 3. Prerequisites

Use **Bash on Ubuntu or RHEL (WSL2 on Windows works)**. Run commands from the extracted repository root unless otherwise indicated.

- Terraform 1.10 or newer, AWS CLI v2, Git, Docker Engine with Compose and Buildx.
- Python 3.12 and Node.js 22 are needed only for running apps/tests outside Docker.
- An AWS account with authorized permissions for the resources you will provision. Prefer short-lived credentials or an IAM Identity Center profile, not AWS root credentials.
- Your public IPv4 address in CIDR notation, e.g. your actual IP followed by `/32`. The example `203.0.113.10/32` is a non-routable documentation placeholder. You must replace it.
- Optional existing EC2 key pair in the chosen region for SSH troubleshooting. Without a key, inbound SSH is disabled.

Check tools and identity:

```bash
terraform version
aws --version
docker version
docker compose version
docker buildx version
aws sts get-caller-identity
```

If using an SSO profile, run `aws sso login --profile YOUR_PROFILE`, then `export AWS_PROFILE=YOUR_PROFILE`. Set region:

```bash
export AWS_DEFAULT_REGION=ap-southeast-1
```

**Do not paste keys into code, state config, or GitHub.** If an AWS Organizations SCP explicitly denies ECR authentication, an IAM allow (or another member-account user) cannot override it. Contact the administrator for an approved lab account or policy change; do not try to bypass organizational restrictions.

**Cost warning:** AWS resources can incur charges from the moment you apply. EC2, EBS, public IPv4, ALB, Fargate, CloudWatch, ECR and Cloud Map charges vary by usage and region. Deploy one architecture at a time, capture evidence, then destroy it. Use AWS Pricing Calculator and a budget alert before deployment. No guarantee of free-tier eligibility.

## 4. Run and test locally first

```bash
docker compose up -d --build --wait
bash scripts/smoke-test.sh http://localhost:3000 http://localhost:5000
```

Open [http://localhost:3000](http://localhost:3000). Add a task, mark it complete, then delete it. Both public health routes should respond:

```bash
curl -fsS http://localhost:3000/api/health
curl -fsS http://localhost:3000/api/backend-health
curl -fsS http://localhost:5000/api/info
docker compose down
```

Or launch without Docker, in two Bash terminals:

```bash
cd application/backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
python -m unittest -v
gunicorn --bind 127.0.0.1:5000 --workers 1 --threads 4 app:app
```

```bash
cd application/frontend
npm ci
npm test
FLASK_API_URL=http://127.0.0.1:5000 npm start
```

The Express entry point is **app.js**, and the environment variable is **FLASK_API_URL** in every architecture. If you are using PowerShell rather than Bash, set it with `$env:FLASK_API_URL = "http://127.0.0.1:5000"` before starting Node. The Terraform instructions below use Bash.

## 5. Create remote state once

The S3 backend needs an existing bucket. Bootstrap creates it using a separate **local state** file so it can be initialized before the bucket exists. Back up that local state securely and never commit it.

```bash
cp infra/bootstrap/terraform.tfvars.example infra/bootstrap/terraform.tfvars
# Edit terraform.tfvars: choose a globally unique bucket name and your region.
terraform -chdir=infra/bootstrap init
terraform -chdir=infra/bootstrap validate
terraform -chdir=infra/bootstrap plan -out=tfplan
terraform -chdir=infra/bootstrap apply tfplan
STATE_BUCKET=$(terraform -chdir=infra/bootstrap output -raw bucket_name)
bash scripts/configure-backends.sh "$STATE_BUCKET" "$AWS_DEFAULT_REGION"
```

The state bucket has versioning, SSE-S3 encryption, public access blocking, a TLS-only bucket policy, and protection against accidental Terraform destruction. Each architecture uses a different S3 key and native S3 state locking (`use_lockfile=true`). You need permissions for the lock and state objects.

If your account already has a suitable approved state bucket, skip bootstrap and use `bash scripts/configure-backends.sh YOUR_BUCKET YOUR_REGION`. It preserves existing configuration files rather than overwriting them.

## 6. Part 1: Single EC2

```bash
cp infra/part1-single-ec2/terraform.tfvars.example infra/part1-single-ec2/terraform.tfvars
# Edit allowed_cidr and optional ssh_key_name. Change region if needed.
terraform -chdir=infra/part1-single-ec2 init -backend-config=backend.tfbackend
terraform -chdir=infra/part1-single-ec2 validate
terraform -chdir=infra/part1-single-ec2 plan -out=tfplan
terraform -chdir=infra/part1-single-ec2 apply tfplan
terraform -chdir=infra/part1-single-ec2 output
FRONTEND=$(terraform -chdir=infra/part1-single-ec2 output -raw frontend_url)
BACKEND=$(terraform -chdir=infra/part1-single-ec2 output -raw backend_url)
```

The EC2 launch completes before cloud-init finishes; wait a few minutes for installation. Open the frontend URL from the output, then:

```bash
bash scripts/smoke-test.sh "$FRONTEND" "$BACKEND"
```

Capture the Terraform output, EC2 instance, frontend page, and health results for your assignment. Clean up this stage before deploying another:

```bash
bash scripts/cleanup.sh part1
```

## 7. Part 2: Separate EC2 instances

```bash
cp infra/part2-dual-ec2/terraform.tfvars.example infra/part2-dual-ec2/terraform.tfvars
# Edit allowed_cidr, region and optional key name.
terraform -chdir=infra/part2-dual-ec2 init -backend-config=backend.tfbackend
terraform -chdir=infra/part2-dual-ec2 validate
terraform -chdir=infra/part2-dual-ec2 plan -out=tfplan
terraform -chdir=infra/part2-dual-ec2 apply tfplan
terraform -chdir=infra/part2-dual-ec2 output
FRONTEND=$(terraform -chdir=infra/part2-dual-ec2 output -raw frontend_url)
BACKEND=$(terraform -chdir=infra/part2-dual-ec2 output -raw backend_url)
```

After both cloud-init scripts finish:

```bash
bash scripts/smoke-test.sh "$FRONTEND" "$BACKEND"
bash scripts/cleanup.sh part2
```

The frontend uses the backend **private IP**, not its ephemeral public IP, for API traffic. Backend SG admits port 5000 from the frontend SG and your allowed external CIDR. Both applications can be tested externally from that CIDR as required by the assignment. Avoid unrestricted public exposure.

## 8. Part 3: Docker, ECR, ECS, VPC and ALB

### 8.1 Provision repositories and push the images

```bash
cp infra/part3-ecr/terraform.tfvars.example infra/part3-ecr/terraform.tfvars
# Edit region/name; use the same name and region for infra/part3-ecs.
terraform -chdir=infra/part3-ecr init -backend-config=backend.tfbackend
terraform -chdir=infra/part3-ecr validate
terraform -chdir=infra/part3-ecr plan -out=tfplan
terraform -chdir=infra/part3-ecr apply tfplan
bash scripts/ecr-push.sh v1
```

ECR tags are immutable. Use a new tag (`v2`, a commit SHA, etc.) for every subsequent build. Both images are built and pushed as Linux amd64, matching the Fargate task definitions. The task definitions resolve the chosen tag to an image digest so deployments are reproducible.

If the first image push succeeded but the second failed, don't push the first same tag again. Push only the missing image or choose a new unused tag for both. See [troubleshooting](docs/TROUBLESHOOTING.md).

### 8.2 Provision the ECS stack

```bash
cp infra/part3-ecs/terraform.tfvars.example infra/part3-ecs/terraform.tfvars
# Edit allowed_cidr and match the ECR name, region and image_tag.
terraform -chdir=infra/part3-ecs init -backend-config=backend.tfbackend
terraform -chdir=infra/part3-ecs validate
terraform -chdir=infra/part3-ecs plan -out=tfplan
terraform -chdir=infra/part3-ecs apply tfplan
terraform -chdir=infra/part3-ecs output
ALB=$(terraform -chdir=infra/part3-ecs output -raw frontend_url)
```

Wait until the two ECS services are stable and ALB target groups are healthy. Then:

```bash
bash scripts/smoke-test.sh "$ALB"
curl -fsS "$ALB/api/info"
```

The second command **directly exercises the Flask target group** via the listener rule. The smoke test exercises the Express default target group and the private Flask connection. Check actual ECS service status and target group health:

```bash
CLUSTER=$(terraform -chdir=infra/part3-ecs output -raw cluster_name)
aws ecs describe-services --cluster "$CLUSTER" --services flask-backend express-frontend --query 'services[].{name:serviceName,running:runningCount,desired:desiredCount,status:status}'
for target in backend_target_group_arn frontend_target_group_arn; do
  ARN=$(terraform -chdir=infra/part3-ecs output -raw "$target")
  aws elbv2 describe-target-health --target-group-arn "$ARN"
done
```

If you are not permitted to create IAM roles, ask your AWS administrator for an approved ECS task execution role, then set `existing_execution_role_arn` in the ECS tfvars. You still require `iam:PassRole` restricted to that role. The apps need no AWS task role because they do not call AWS APIs.

### 8.3 Cleanup

```bash
# Removes ECS, ALB, logs, VPC, discovery, etc.; preserves ECR by default:
bash scripts/cleanup.sh part3

# Optional when you are certain you no longer need images:
terraform -chdir=infra/part3-ecr destroy -var='force_delete_images=true'
```

Keep remote state until you've confirmed all architectures are destroyed. The versioned state bucket is deliberately protected and may incur small storage charges. Its eventual removal is a separate manual retirement procedure, documented in [troubleshooting](docs/TROUBLESHOOTING.md). Never delete state first.

## 9. CI and repository publication

```bash
bash scripts/validate.sh
git init
git add .
git status
git commit -m "Build Flask Express AWS Terraform portfolio"
git branch -M main
# Create your own EMPTY GitHub repository, then:
git remote add origin https://github.com/YOUR_USERNAME/flask-express-terraform.git
git push -u origin main
```

Do not overwrite an existing assignment repo. If you already have one, create a fresh branch or copy these files after reviewing changes. The included GitHub Actions workflow runs tests, Terraform formatting/validation and Docker Compose smoke tests on pushes and pull requests. It **does not deploy** to AWS or require AWS secrets.

Review staged files before committing; state, plan files, tfvars, backend config and credentials are excluded by `.gitignore`. The committed provider and npm lockfiles aid repeatability.

## 10. Make this interview-ready

- Review [test results](docs/TEST_RESULTS.md), then use the [evidence checklist](docs/EVIDENCE.md) for actual deploy and cleanup screenshots.
- Explain how the backend URL changes from localhost to private EC2 IP to Cloud Map DNS, while the app stays the same.
- Explain why Fargate uses image digests, task execution role, separate SGs and ALB health checks.
- Be precise about what you tested; do not claim live AWS deployment until you have actually run it.
- Production upgrades: private task subnets with VPC endpoints/NAT, HTTPS with ACM, persistent database, least-privilege IAM, secrets management, backups, autoscaling, better observability, image updates and authentication.

A demo task list intentionally stores data in memory and is unauthenticated. Use a single backend worker/task; data disappears when Flask restarts. It is not suitable for sensitive data or production scale.

### References

- [Terraform S3 backend and state locking](https://developer.hashicorp.com/terraform/language/backend/s3)
- [AWS EC2 user data](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/user-data.html)
- [ECS service discovery](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/service-discovery.html)
- [ECS task execution IAM roles](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/security-iam-roles.html)
- [AWS provider ECS service reference](https://registry.terraform.io/providers/hashicorp/aws/5.100.0/docs/resources/ecs_service)
- [AWS Pricing Calculator](https://calculator.aws/)
