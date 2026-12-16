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

module "database" {
  source = "../../modules/database"

  name = var.name
  env  = var.env

  db_subnet_ids = module.network.db_subnet_ids
  db_sg_id      = module.network.db_sg_id

  # dev settings (prod flips these)
  multi_az                    = false
  deletion_protection         = false
  skip_final_snapshot         = true
  secret_recovery_window_days = 0 # 7 in prod
}

output "database_url_secret_arn" {
  value = module.database.database_url_secret_arn
}