variable "region" {
  type    = string
  default = "ap-southeast-1"
}
variable "name" {
  type    = string
  default = "cloudtasks-ecs"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,20}[a-z0-9]$", var.name))
    error_message = "Use 3–22 lowercase letters, numbers, and hyphens."
  }
}
variable "allowed_cidr" {
  type        = string
  description = "Public IPv4 CIDR allowed to reach the ALB (prefer /32)."
  validation {
    condition     = can(cidrnetmask(var.allowed_cidr))
    error_message = "Specify a valid IPv4 CIDR."
  }
}
variable "image_tag" {
  type        = string
  description = "Existing immutable tag in both ECR repositories, for example v1."
}
variable "existing_execution_role_arn" {
  type        = string
  default     = null
  description = "Optional pre-provisioned ECS execution role; must trust ecs-tasks and permit ECR pulls and CloudWatch Logs."
}
