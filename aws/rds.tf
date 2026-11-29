locals {
  database_identifier = substr(
    replace(lower("${var.project_name}-${var.environment}-postgres"), "_", "-"),
    0,
    63
  )
}

resource "aws_db_subnet_group" "app" {
  name        = "${var.project_name}-${var.environment}-db"
  description = "Private subnets for the application PostgreSQL database."
  subnet_ids  = aws_subnet.private[*].id

  tags = {
    Name        = "${var.project_name}-${var.environment}-db"
    Environment = var.environment
    Project     = var.project_name
  }
}

resource "aws_db_instance" "app" {
  #checkov:skip=CKV2_AWS_30: Logging every statement and statements over 1 ms can expose sensitive SQL values and create excessive CloudWatch volume; retain standard PostgreSQL and upgrade logs instead.
  #checkov:skip=CKV_AWS_161: IAM DB authentication requires 300-1000 MiB of extra memory; this 1-GiB db.t3.micro uses Secrets Manager credentials, so enabling it risks reliable database connectivity.
  #checkov:skip=CKV_AWS_354: The existing RDS encryption key is AWS-managed; a dedicated customer-managed key adds recurring cost and was not approved.
  #checkov:skip=CKV_AWS_118: Enhanced Monitoring adds CloudWatch log volume and is not required for the existing RDS metric alarms on this cost-constrained db.t3.micro.
  #checkov:skip=CKV_AWS_157: Multi-AZ would add a standby database and materially increase cost; keep the existing single-AZ deployment until high-availability cost is approved.
  identifier                  = local.database_identifier
  engine                      = "postgres"
  instance_class              = var.database_instance_class
  db_name                     = "appdb"
  username                    = "dbadmin"
  port                        = var.database_port
  manage_master_user_password = true

  allocated_storage = 20
  storage_type      = "gp2"
  storage_encrypted = true

  db_subnet_group_name   = aws_db_subnet_group.app.name
  vpc_security_group_ids = [aws_security_group.database.id]
  publicly_accessible    = false
  multi_az               = var.database_multi_az

  backup_retention_period    = 1
  backup_window              = "03:00-04:00"
  maintenance_window         = "sun:04:30-sun:05:30"
  auto_minor_version_upgrade = true
  apply_immediately          = false

  enabled_cloudwatch_logs_exports       = ["postgresql", "upgrade"]
  copy_tags_to_snapshot                 = true
  deletion_protection                   = true
  skip_final_snapshot                   = false
  final_snapshot_identifier             = "${local.database_identifier}-final"
  performance_insights_enabled          = true
  performance_insights_retention_period = 7

  lifecycle {
    prevent_destroy = true
  }

  depends_on = [
    aws_cloudwatch_log_group.postgresql,
    aws_cloudwatch_log_group.upgrade,
  ]

  tags = {
    Name        = "${var.project_name}-${var.environment}-postgres"
    Environment = var.environment
    Project     = var.project_name
  }
}

output "database_endpoint" {
  description = "Private DNS endpoint for the PostgreSQL database."
  value       = aws_db_instance.app.address
}

output "database_port" {
  description = "Port used by the PostgreSQL database."
  value       = aws_db_instance.app.port
}

output "database_name" {
  description = "Name of the application PostgreSQL database."
  value       = aws_db_instance.app.db_name
}

output "database_secret_arn" {
  description = "ARN of the AWS-managed Secrets Manager secret for the database master credentials."
  value       = aws_db_instance.app.master_user_secret[0].secret_arn
}
