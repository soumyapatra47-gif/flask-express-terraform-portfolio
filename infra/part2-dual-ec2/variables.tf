variable "region" {
  type    = string
  default = "ap-southeast-1"
}
variable "name" {
  type    = string
  default = "cloudtasks"
}
variable "allowed_cidr" {
  type        = string
  description = "Your public IPv4 CIDR (prefer a /32); 0.0.0.0/0 intentionally exposes the lab."
  validation {
    condition     = can(cidrnetmask(var.allowed_cidr))
    error_message = "Specify a valid IPv4 CIDR."
  }
}
variable "instance_type" {
  type    = string
  default = "t3.micro"
}
variable "ssh_key_name" {
  type        = string
  default     = null
  description = "Optional existing EC2 key pair in the selected region. SSH is disabled when null."
}
variable "node_version" {
  type    = string
  default = "22.22.0"
}
