provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "devsecops-platform"
      Environment = var.env
      ManagedBy   = "terraform"
    }
  }
}