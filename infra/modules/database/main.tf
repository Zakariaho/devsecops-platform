locals {
  prefix = "${var.name}-${var.env}"
}

# 1) Password: alphanumeric only, so it never needs URL-encoding in DATABASE_URL
resource "random_password" "db" {
  length  = 32
  special = false
}

# 2) Subnet group built from the ISOLATED subnets
resource "aws_db_subnet_group" "this" {
  name       = "${local.prefix}-db"
  subnet_ids = var.db_subnet_ids

  tags = { Name = "${local.prefix}-db-subnet-group" }
}

# 3) The database
resource "aws_db_instance" "this" {
  identifier = "${local.prefix}-db"

  engine            = "postgres"
  engine_version    = var.engine_version
  instance_class    = var.instance_class
  allocated_storage = var.allocated_storage
  storage_type      = "gp3"

  db_name  = var.db_name
  username = var.db_username
  password = random_password.db.result

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [var.db_sg_id]
  publicly_accessible    = false

  storage_encrypted                   = true
  iam_database_authentication_enabled = true
  auto_minor_version_upgrade          = true
  copy_tags_to_snapshot               = true

  backup_retention_period   = var.backup_retention_days
  multi_az                  = var.multi_az
  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${local.prefix}-db-final"

  tags = { Name = "${local.prefix}-db" }
}

# 4) The secret your app will receive as DATABASE_URL
resource "aws_secretsmanager_secret" "database_url" {
  name                    = "${var.name}/${var.env}/database-url"
  description             = "DATABASE_URL for ${local.prefix}"
  recovery_window_in_days = var.secret_recovery_window_days
}

resource "aws_secretsmanager_secret_version" "database_url" {
  secret_id = aws_secretsmanager_secret.database_url.id

  # .address = hostname only. NOT .endpoint, which already includes ":5432".
  secret_string = "postgresql+psycopg://${var.db_username}:${random_password.db.result}@${aws_db_instance.this.address}:5432/${var.db_name}"
}