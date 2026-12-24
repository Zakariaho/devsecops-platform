variable "region" {
  type    = string
  default = "eu-north-1"
}

variable "name" {
  type    = string
  default = "notes-api"
}

variable "env" {
  type    = string
  default = "prod" # was "dev"
}

variable "image_tag" {
  description = "Image tag to deploy. Phase 5 CI overrides this with the git SHA."
  type        = string
  default     = "bootstrap"
}

variable "protect" {
  description = "true = real prod protections. Set false only to tear down a demo."
  type        = bool
  default     = true
}

variable "alert_email" {
  description = "Where alarms are sent. Set with TF_VAR_alert_email."
  type        = string
  sensitive   = true
}