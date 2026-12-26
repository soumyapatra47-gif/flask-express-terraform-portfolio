# Verification performed while preparing this repository

Date: 26 December 2026

| Check | Result |
|---|---|
| Flask unit tests | PASS: 2 tests, including full CRUD and invalid payload handling |
| Express unit test | PASS: UI, health, request proxy and upstream failure handling |
| Direct end-to-end Flask + Express smoke test | PASS: real Gunicorn and Node processes; UI, both health checks and CRUD |
| npm dependency audit | PASS: no vulnerabilities reported by npm at preparation time |
| Terraform fmt/check | PASS for all Terraform files (Terraform 1.10.5) |
| Terraform init -backend=false | PASS for all five root configurations; AWS provider v5.100.0 locked |
| EC2 cloud-init rendering | PASS: actual Terraform template rendered for both services; combined gzip payload 12,206 bytes, below EC2 16 KiB limit; Bash syntax checked |
| Shell scripts | PASS: Bash syntax checks |
| Terraform provider schema validation | NOT COMPLETED: the execution environment denied Unix socket creation needed by Terraform's AWS provider plugin; rerun `bash scripts/validate.sh` locally/in GitHub Actions. |
| Docker image build/Compose | NOT RUN here: a Docker daemon was unavailable. Included CI exercises both images and Compose. |
| AWS plan/apply/live endpoints | NOT RUN: no authorized AWS deployment session was used, and no resources were created or charges incurred by project preparation. |

**Next:** Run `bash scripts/validate.sh` locally/CI, then follow README through each authorized AWS deployment. Record the actual results in EVIDENCE.md. The environment-specific validation limitation is not evidence of a broken configuration nor proof that all provider arguments are correct.
