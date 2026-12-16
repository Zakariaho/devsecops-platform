variable "name" {
  description = "Project name prefix, e.g. notes-api"
  type        = string
}

variable "env" {
  description = "Environment name, e.g. dev or prod"
  type        = string
}

variable "db_subnet_ids" {
  description = "Isolated subnet IDs for the DB subnet group"
  type        = list(string)
}

variable "db_sg_id" {
  description = "Security group ID attached to the database"
  type        = string
}

variable "instance_class" {
  type    = string
  default = "db.t4g.micro"
}

variable "allocated_storage" {
  type    = number
  default = 20
}

variable "engine_version" {
  description = "Matches postgres:16-alpine in docker-compose"
  type        = string
  default     = "16"
}

variable "db_name" {
  type    = string
  default = "notes"
}

variable "db_username" {
  type    = string
  default = "notes"
}

variable "backup_retention_days" {
  description = "Lower this to 1 if a new free-plan AWS account rejects 7"
  type        = number
  default     = 1
}

variable "multi_az" {
  type = bool
}

variable "deletion_protection" {
  type = bool
}

variable "skip_final_snapshot" {
  type = bool
}

variable "secret_recovery_window_days" {
  description = "0 = delete the secret immediately on destroy (dev). 7 to 30 for prod."
  type        = number
  default     = 7
}