variable "name" {
  type = string
}

variable "env" {
  type = string
}

variable "region" {
  type = string
}

# ---- wiring from other modules ----
variable "vpc_id" {
  type = string
}

variable "public_subnet_ids" {
  type = list(string)
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "alb_sg_id" {
  type = string
}

variable "app_sg_id" {
  type = string
}

variable "ecr_repository_url" {
  type = string
}

variable "database_url_secret_arn" {
  type = string
}

# ---- knobs ----
variable "image_tag" {
  description = "Image tag to deploy. CI passes the git SHA in Phase 5."
  type        = string
}

variable "desired_count" {
  type    = number
  default = 1
}

variable "app_port" {
  type    = number
  default = 8000
}

variable "cpu" {
  type    = number
  default = 256
}

variable "memory" {
  type    = number
  default = 512
}

variable "log_retention_days" {
  type    = number
  default = 14
}

variable "alb_deletion_protection" {
  description = "false in dev so terraform destroy works, true in prod"
  type        = bool
  default     = false
}