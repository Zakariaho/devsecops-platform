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
  description = "Repo subject prefix as GitHub puts it in the OIDC sub claim: owner@ownerId/repo@repoId"
  type        = string
}