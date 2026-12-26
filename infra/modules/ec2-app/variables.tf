variable "name" { type = string }
variable "subnet_id" { type = string }
variable "security_group_ids" { type = list(string) }
variable "instance_type" { type = string }
variable "ami_id" { type = string }
variable "ssh_key_name" {
  type    = string
  default = null
}
variable "install_backend" { type = bool }
variable "install_frontend" { type = bool }
variable "backend_url" {
  type    = string
  default = "http://127.0.0.1:5000"
}
variable "node_version" {
  type    = string
  default = "22.22.0"
}
