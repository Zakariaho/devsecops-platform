variable "region" {
  description = "AWS region for the state bucket"
  type        = string
  default     = "eu-north-1"
}

variable "project" {
  description = "Prefix for the bucket name"
  type        = string
  default     = "notes-api"
}

variable "github_repository" {
  description = "GitHub repo allowed to assume the CI roles, as owner/repo"
  type        = string
}