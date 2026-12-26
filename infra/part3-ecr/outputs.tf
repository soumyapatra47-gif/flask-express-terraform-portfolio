output "backend_repository_url" { value = aws_ecr_repository.app["flask-backend"].repository_url }
output "frontend_repository_url" { value = aws_ecr_repository.app["express-frontend"].repository_url }
output "backend_repository_name" { value = aws_ecr_repository.app["flask-backend"].name }
output "frontend_repository_name" { value = aws_ecr_repository.app["express-frontend"].name }
output "region" { value = var.region }
