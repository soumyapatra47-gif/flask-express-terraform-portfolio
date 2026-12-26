output "frontend_url" { value = "http://${module.frontend.public_ip}:3000" }
output "backend_url" { value = "http://${module.backend.public_ip}:5000" }
output "frontend_instance_id" { value = module.frontend.instance_id }
output "backend_instance_id" { value = module.backend.instance_id }
output "backend_private_ip" { value = module.backend.private_ip }
