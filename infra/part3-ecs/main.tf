module "network" {
  source = "../modules/network"
  name   = var.name
  cidr   = "10.30.0.0/16"
}
locals {
  apps = {
    flask-backend    = { port = 5000, suffix = "backend" }
    express-frontend = { port = 3000, suffix = "frontend" }
  }
}
data "aws_ecr_repository" "app" {
  for_each = local.apps
  name     = "${var.name}/${each.key}"
}
data "aws_ecr_image" "app" {
  for_each        = local.apps
  repository_name = data.aws_ecr_repository.app[each.key].name
  image_tag       = var.image_tag
}
data "aws_partition" "current" {}
resource "aws_security_group" "alb" {
  name_prefix = "${var.name}-alb-"
  description = "Public HTTP ingress from approved CIDR"
  vpc_id      = module.network.vpc_id
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.allowed_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
resource "aws_security_group" "frontend" {
  name_prefix = "${var.name}-front-"
  description = "Frontend only from ALB"
  vpc_id      = module.network.vpc_id
  ingress {
    from_port       = 3000
    to_port         = 3000
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
resource "aws_security_group" "backend" {
  name_prefix = "${var.name}-back-"
  description = "Backend only from frontend and ALB"
  vpc_id      = module.network.vpc_id
  ingress {
    from_port       = 5000
    to_port         = 5000
    protocol        = "tcp"
    security_groups = [aws_security_group.frontend.id, aws_security_group.alb.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
resource "aws_lb" "app" {
  name               = "${var.name}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = module.network.ready_subnet_ids
}
resource "aws_lb_target_group" "app" {
  for_each    = local.apps
  name        = "${var.name}-${each.value.suffix}"
  port        = each.value.port
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = module.network.vpc_id
  health_check {
    path                = "/api/health"
    matcher             = "200"
    interval            = 30
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app["express-frontend"].arn
  }
}
resource "aws_lb_listener_rule" "backend_info" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 10
  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app["flask-backend"].arn
  }
  condition {
    path_pattern { values = ["/api/info"] }
  }
}
resource "aws_service_discovery_private_dns_namespace" "app" {
  name = "${var.name}.internal"
  vpc  = module.network.vpc_id
}
resource "aws_service_discovery_service" "backend" {
  name = "flask"
  dns_config {
    namespace_id   = aws_service_discovery_private_dns_namespace.app.id
    routing_policy = "MULTIVALUE"
    dns_records {
      ttl  = 10
      type = "A"
    }
  }
  health_check_custom_config { failure_threshold = 1 }
}
resource "aws_ecs_cluster" "app" {
  name = var.name
}
resource "aws_cloudwatch_log_group" "app" {
  for_each          = local.apps
  name              = "/ecs/${var.name}/${each.key}"
  retention_in_days = 7
}
resource "aws_iam_role" "execution" {
  count       = var.existing_execution_role_arn == null ? 1 : 0
  name_prefix = "${var.name}-exec-"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}
resource "aws_iam_role_policy_attachment" "execution" {
  count      = var.existing_execution_role_arn == null ? 1 : 0
  role       = aws_iam_role.execution[0].name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}
locals {
  execution_role_arn = var.existing_execution_role_arn != null ? var.existing_execution_role_arn : aws_iam_role.execution[0].arn
  backend_url        = "http://flask.${aws_service_discovery_private_dns_namespace.app.name}:5000"
}
resource "aws_ecs_task_definition" "app" {
  for_each                 = local.apps
  family                   = "${var.name}-${each.value.suffix}"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = local.execution_role_arn
  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }
  container_definitions = jsonencode([{
    name         = each.key
    image        = "${data.aws_ecr_repository.app[each.key].repository_url}@${data.aws_ecr_image.app[each.key].image_digest}"
    essential    = true
    portMappings = [{ containerPort = each.value.port, protocol = "tcp" }]
    environment = each.key == "express-frontend" ? [
      { name = "FLASK_API_URL", value = local.backend_url },
      { name = "PORT", value = "3000" }
    ] : []
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.app[each.key].name
        awslogs-region        = var.region
        awslogs-stream-prefix = "ecs"
      }
    }
    healthCheck = {
      command     = each.key == "flask-backend" ? ["CMD-SHELL", "python -c \"import urllib.request; urllib.request.urlopen('http://127.0.0.1:5000/api/health',timeout=3)\""] : ["CMD-SHELL", "node -e \"fetch('http://127.0.0.1:3000/api/health').then(r=>{if(!r.ok)process.exit(1)}).catch(()=>process.exit(1))\""]
      interval    = 30
      timeout     = 5
      retries     = 3
      startPeriod = 30
    }
  }])
  depends_on = [aws_iam_role_policy_attachment.execution]
}
resource "aws_ecs_service" "app" {
  for_each                           = local.apps
  name                               = each.key
  cluster                            = aws_ecs_cluster.app.id
  task_definition                    = aws_ecs_task_definition.app[each.key].arn
  desired_count                      = 1
  launch_type                        = "FARGATE"
  health_check_grace_period_seconds  = 60
  wait_for_steady_state              = true
  deployment_minimum_healthy_percent = 0
  deployment_maximum_percent         = 200
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }
  network_configuration {
    subnets          = module.network.ready_subnet_ids
    security_groups  = [each.key == "flask-backend" ? aws_security_group.backend.id : aws_security_group.frontend.id]
    assign_public_ip = true
  }
  load_balancer {
    target_group_arn = aws_lb_target_group.app[each.key].arn
    container_name   = each.key
    container_port   = each.value.port
  }
  dynamic "service_registries" {
    for_each = each.key == "flask-backend" ? [aws_service_discovery_service.backend.arn] : []
    content { registry_arn = service_registries.value }
  }
  depends_on = [aws_lb_listener.http, aws_lb_listener_rule.backend_info]
}
