variable "name" {
  description = "Project name prefix, e.g. notes-api"
  type        = string
}

variable "env" {
  description = "Environment name, e.g. dev or prod"
  type        = string
}

variable "force_delete" {
  description = "Allow destroying the repository even if it still has images"
  type        = bool
  default     = false
}

variable "max_tagged_images" {
  description = "How many images to keep before the oldest expire"
  type        = number
  default     = 20
}