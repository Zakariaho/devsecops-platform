output "database_url_secret_arn" {
  value = aws_secretsmanager_secret_version.database_url.secret_arn
}

output "db_address" {
  value = aws_db_instance.this.address
}

output "db_instance_identifier" {
  value = aws_db_instance.this.identifier
}