module "network" {
  source = "../modules/network"
  name   = var.name
  cidr   = "10.20.0.0/16"
}
resource "aws_security_group" "frontend" {
  name_prefix = "${var.name}-frontend-"
  description = "Express UI"
  vpc_id      = module.network.vpc_id
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  dynamic "ingress" {
    for_each = var.ssh_key_name == null ? [3000] : [22, 3000]
    content {
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      cidr_blocks = [var.allowed_cidr]
    }
  }
}
resource "aws_security_group" "backend" {
  name_prefix = "${var.name}-backend-"
  description = "Flask API, from Express or approved external CIDR"
  vpc_id      = module.network.vpc_id
  ingress {
    from_port       = 5000
    to_port         = 5000
    protocol        = "tcp"
    security_groups = [aws_security_group.frontend.id]
  }
  dynamic "ingress" {
    for_each = var.ssh_key_name == null ? [5000] : [22, 5000]
    content {
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      cidr_blocks = [var.allowed_cidr]
    }
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
module "backend" {
  source             = "../modules/ec2-app"
  name               = "${var.name}-backend"
  subnet_id          = module.network.ready_subnet_ids[0]
  security_group_ids = [aws_security_group.backend.id]
  instance_type      = var.instance_type
  ami_id             = data.aws_ami.ubuntu.id
  ssh_key_name       = var.ssh_key_name
  install_backend    = true
  install_frontend   = false
}
module "frontend" {
  source             = "../modules/ec2-app"
  name               = "${var.name}-frontend"
  subnet_id          = module.network.ready_subnet_ids[1]
  security_group_ids = [aws_security_group.frontend.id]
  instance_type      = var.instance_type
  ami_id             = data.aws_ami.ubuntu.id
  ssh_key_name       = var.ssh_key_name
  install_backend    = false
  install_frontend   = true
  node_version       = var.node_version
  backend_url        = "http://${module.backend.private_ip}:5000"
}
