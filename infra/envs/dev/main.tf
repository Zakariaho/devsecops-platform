module "network" {
  source = "../../modules/network"

  name = var.name
  env  = var.env
}

output "vpc_id" {
  value = module.network.vpc_id
}

module "ecr" {
  source = "../../modules/ecr"

  name         = var.name
  env          = var.env
  force_delete = true
}

output "ecr_repository_url" {
  value = module.ecr.repository_url
}