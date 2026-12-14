variable "name" {
  description = "Project name prefix, e.g. notes-api"
  type        = string
}

variable "env" {
  description = "Environment name, e.g. dev or prod"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "az_count" {
  description = "How many Availability Zones to spread subnets across"
  type        = number
  default     = 2
}

variable "app_port" {
  description = "Port the app container listens on"
  type        = number
  default     = 8000
}

variable "flow_log_retention_days" {
  description = "How long to keep VPC flow logs"
  type        = number
  default     = 14
}