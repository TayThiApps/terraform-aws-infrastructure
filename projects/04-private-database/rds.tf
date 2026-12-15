# Random password for RDS master user
# WARNING: This password is stored in Terraform state. See README for security considerations.
resource "random_password" "db_password" {
  count = var.enable_rds ? 1 : 0

  length           = 24
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

# DB Subnet Group (requires subnets in at least 2 AZs)
resource "aws_db_subnet_group" "main" {
  count = var.enable_rds ? 1 : 0

  name_prefix = "${local.name_prefix}-"
  description = "Subnet group for RDS PostgreSQL in private database subnets"
  subnet_ids  = [aws_subnet.database_a.id, aws_subnet.database_b.id]

  tags = {
    Name = "${local.name_prefix}-db-subnet-group"
  }
}

# RDS PostgreSQL Instance
resource "aws_db_instance" "postgresql" {
  count = var.enable_rds ? 1 : 0

  identifier_prefix = "${local.name_prefix}-"

  # Engine configuration
  # PostgreSQL 16 is supported by RDS and compatible with db.t4g.micro
  engine         = "postgres"
  engine_version = var.db_engine_version

  # Instance configuration
  # db.t4g.micro may be eligible under the 12-month AWS Free Tier promotional offer
  # Verify account eligibility before deployment
  instance_class    = var.db_instance_class
  allocated_storage = var.db_allocated_storage
  storage_type      = "gp2"
  storage_encrypted = true
  # Note: max_allocated_storage is omitted to disable storage autoscaling

  # Database configuration
  db_name  = var.db_name
  username = var.db_username
  password = random_password.db_password[0].result
  port     = 5432

  # Network configuration
  db_subnet_group_name   = aws_db_subnet_group.main[0].name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false
  multi_az               = false # Single-AZ for cost optimization

  # Backup configuration
  backup_retention_period = var.db_backup_retention_period
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  # Deletion settings (suitable for temporary lab)
  deletion_protection       = var.db_deletion_protection
  skip_final_snapshot       = var.db_skip_final_snapshot
  final_snapshot_identifier = var.db_skip_final_snapshot ? null : "${local.name_prefix}-final-snapshot"
  delete_automated_backups  = true

  # Disable paid monitoring features
  performance_insights_enabled = false
  monitoring_interval          = 0

  # Other settings
  auto_minor_version_upgrade = true
  copy_tags_to_snapshot      = true
  apply_immediately          = true
  ca_cert_identifier         = "rds-ca-rsa2048-g1"

  tags = {
    Name = "${local.name_prefix}-postgresql"
  }
}
