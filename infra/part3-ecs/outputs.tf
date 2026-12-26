output "frontend_url" { value = "http://${aws_lb.app.dns_name}" }
output "backend_info_url" { value = "http://${aws_lb.app.dns_name}/api/info" }
output "cluster_name" { value = aws_ecs_cluster.app.name }
output "backend_service" { value = aws_ecs_service.app["flask-backend"].name }
output "frontend_service" { value = aws_ecs_service.app["express-frontend"].name }
output "backend_target_group_arn" { value = aws_lb_target_group.app["flask-backend"].arn }
output "frontend_target_group_arn" { value = aws_lb_target_group.app["express-frontend"].arn }
