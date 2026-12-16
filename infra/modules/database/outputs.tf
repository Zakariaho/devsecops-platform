output "database_url_secret_arn" {
  value = aws_secretsmanager_secret.database_url.arn
}

output "db_address" {
  value = aws_db_instance.this.address
}

output "db_instance_identifier" {
  value = aws_db_instance.this.identifier
}