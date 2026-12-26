module "network" {
  source       = "../modules/network"
  name         = var.name
  cidr         = "10.10.0.0/16"
  subnet_count = 1
}
resource "aws_security_group" "app" {
  name_prefix = "${var.name}-"
  description = "Allow demo API and UI from approved CIDR"
  vpc_id      = module.network.vpc_id
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  dynamic "ingress" {
    for_each = var.ssh_key_name == null ? [3000, 5000] : [22, 3000, 5000]
    content {
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      cidr_blocks = [var.allowed_cidr]
    }
  }
}
module "app" {
  source             = "../modules/ec2-app"
  name               = var.name
  subnet_id          = module.network.ready_subnet_ids[0]
  security_group_ids = [aws_security_group.app.id]
  instance_type      = var.instance_type
  ami_id             = data.aws_ami.ubuntu.id
  ssh_key_name       = var.ssh_key_name
  install_backend    = true
  install_frontend   = true
  node_version       = var.node_version
}
