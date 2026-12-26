# Design decisions to discuss in interviews

| Area | Choice | Why |
|---|---|---|
| Compute | Ubuntu EC2 then Fargate | Show manual host configuration versus managed container scheduling. |
| Configuration | cloud-init + systemd on EC2 | Repeatable bootstrap without manual installation or SSH. Service restarts on failure. |
| Network | Separate VPC per architecture | Isolated, independently destroyable labs. |
| Backend connectivity | Localhost, private IP, then service discovery DNS | Same Express code adapts to different deployment architectures. |
| State | Protected S3, separate keys and native lockfiles | Prevent accidental concurrent state writes and allow recovery. |
| ECR | Immutable tags and digest references | Repeatable identification of deployed artifacts; scanning and retention enabled. |
| ECS IAM | Execution role and no application role | ECS agent pulls and logs; the application has no AWS API needs. |
| Security | CIDR-restricted public endpoints, SG references, IMDSv2, encrypted volumes | Limit unnecessary exposure; lab is still HTTP-only and unauthenticated. |
| ALB | Separate IP target groups; backend info route | Independent health checks and verifiable routing to both services. |
| Cost | No NAT gateway; 1 task per service, small EC2 | Lower-cost lab; still billable. |
| Data | Single in-memory Flask worker | Keeps demo self-contained. Production should use persistent DB and multiple instances. |
| CI | Tests, fmt/validate, Compose smoke | Catch regressions without AWS secrets or automated paid deploys. |
