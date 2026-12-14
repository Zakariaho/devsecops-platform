module "network" {
  source = "../../modules/network"

  name = var.name
  env  = var.env
}

output "vpc_id" {
  value = module.network.vpc_id
}