variable "name" { type = string }
variable "env" { type = string }
variable "region" { type = string }
variable "alb_arn_suffix" { type = string }
variable "target_group_arn_suffix" { type = string }
variable "log_group_name" { type = string }

variable "alert_email" {
  type      = string
  sensitive = true

  validation {
    condition     = can(regex("^[^@ ]+@[^@ ]+$", var.alert_email))
    error_message = "alert_email is empty or invalid. In CI, check the ALERT_EMAIL secret."
  }
}