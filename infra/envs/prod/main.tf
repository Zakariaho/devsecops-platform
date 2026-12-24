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
  force_delete = !var.protect # false = repo with images can't be destroyed by accident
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

  # prod settings
  multi_az                    = true
  deletion_protection         = var.protect
  skip_final_snapshot         = false
  secret_recovery_window_days = 7
  backup_retention_days       = 1  # 7 doesn't work since free plan
}

output "database_url_secret_arn" {
  value = module.database.database_url_secret_arn
}

module "ecs" {
  source = "../../modules/ecs"

  name   = var.name
  env    = var.env
  region = var.region

  vpc_id             = module.network.vpc_id
  public_subnet_ids  = module.network.public_subnet_ids
  private_subnet_ids = module.network.private_subnet_ids
  alb_sg_id          = module.network.alb_sg_id
  app_sg_id          = module.network.app_sg_id

  ecr_repository_url      = module.ecr.repository_url
  database_url_secret_arn = module.database.database_url_secret_arn

  image_tag     = var.image_tag
  desired_count = 2 # one task per AZ

  alb_deletion_protection = var.protect
}

output "alb_dns_name" {
  value = module.ecs.alb_dns_name
}

output "cluster_name" {
  value = module.ecs.cluster_name
}

output "service_name" {
  value = module.ecs.service_name
}

module "monitoring" {
  source = "../../modules/monitoring"

  name        = var.name
  env         = var.env
  region      = var.region
  alert_email = var.alert_email

  alb_arn_suffix          = module.ecs.alb_arn_suffix
  target_group_arn_suffix = module.ecs.target_group_arn_suffix
  log_group_name          = module.ecs.log_group_name
}