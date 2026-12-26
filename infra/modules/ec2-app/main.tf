locals {
  app_dir = "${path.module}/../../../application"
  user_data = templatefile("${path.module}/bootstrap.sh.tftpl", {
    install_backend  = var.install_backend
    install_frontend = var.install_frontend
    backend_url      = var.backend_url
    node_version     = var.node_version
    backend_app      = base64gzip(file("${local.app_dir}/backend/app.py"))
    requirements     = base64gzip(file("${local.app_dir}/backend/requirements.txt"))
    frontend_app     = base64gzip(file("${local.app_dir}/frontend/app.js"))
    frontend_package = base64gzip(file("${local.app_dir}/frontend/package.json"))
    frontend_lock    = base64gzip(file("${local.app_dir}/frontend/package-lock.json"))
    frontend_html    = base64gzip(file("${local.app_dir}/frontend/public/index.html"))
  })
}
resource "aws_instance" "app" {
  ami                         = var.ami_id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = var.security_group_ids
  associate_public_ip_address = true
  key_name                    = var.ssh_key_name
  user_data_base64            = base64gzip(local.user_data)
  user_data_replace_on_change = true
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }
  root_block_device {
    encrypted             = true
    volume_type           = "gp3"
    volume_size           = 12
    delete_on_termination = true
  }
  tags = { Name = var.name }
  lifecycle {
    precondition {
      condition     = length(base64gzip(local.user_data)) <= 21844
      error_message = "Compressed EC2 user data exceeds 16 KiB. Move larger application assets to an artifact store."
    }
  }
}
output "public_ip" { value = aws_instance.app.public_ip }
output "private_ip" { value = aws_instance.app.private_ip }
output "instance_id" { value = aws_instance.app.id }
