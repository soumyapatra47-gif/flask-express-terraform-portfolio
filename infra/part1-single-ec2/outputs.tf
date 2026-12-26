output "frontend_url" { value = "http://${module.app.public_ip}:3000" }
output "backend_url" { value = "http://${module.app.public_ip}:5000" }
output "instance_id" { value = module.app.instance_id }
output "public_ip" { value = module.app.public_ip }
