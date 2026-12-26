variable "region" {
  type    = string
  default = "ap-southeast-1"
}
variable "name" {
  type    = string
  default = "cloudtasks-ecs"
}
variable "force_delete_images" {
  type        = bool
  default     = false
  description = "Set true only if you intentionally want Terraform to delete images during destroy."
}
