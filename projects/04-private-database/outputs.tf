# VPC outputs
output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.main.id
}

output "vpc_cidr" {
  description = "CIDR block of the VPC."
  value       = aws_vpc.main.cidr_block
}

# Subnet outputs
output "public_subnet_id" {
  description = "ID of the public subnet."
  value       = aws_subnet.public.id
}

output "application_subnet_id" {
  description = "ID of the private application subnet."
  value       = aws_subnet.application.id
}

output "database_subnet_ids" {
  description = "IDs of the private database subnets."
  value       = [aws_subnet.database_a.id, aws_subnet.database_b.id]
}

# Gateway outputs
output "internet_gateway_id" {
  description = "ID of the Internet Gateway."
  value       = aws_internet_gateway.main.id
}

output "nat_gateway_id" {
  description = "ID of the NAT Gateway. Destroy after testing to avoid charges."
  value       = aws_nat_gateway.main.id
}

output "nat_gateway_public_ip" {
  description = "Public IP address of the NAT Gateway."
  value       = aws_eip.nat.public_ip
}

# S3 Endpoint output
output "s3_endpoint_id" {
  description = "ID of the S3 Gateway Endpoint."
  value       = aws_vpc_endpoint.s3.id
}

# Security Group outputs
output "ec2_security_group_id" {
  description = "ID of the EC2 security group."
  value       = aws_security_group.ec2.id
}

output "rds_security_group_id" {
  description = "ID of the RDS security group."
  value       = aws_security_group.rds.id
}

# EC2 outputs
output "ec2_instance_id" {
  description = "ID of the EC2 application instance."
  value       = aws_instance.application.id
}

output "ec2_private_ip" {
  description = "Private IP address of the EC2 instance."
  value       = aws_instance.application.private_ip
}

# RDS outputs (conditional)
output "rds_endpoint" {
  description = "Connection endpoint for the RDS instance."
  value       = var.enable_rds ? aws_db_instance.postgresql[0].endpoint : null
}

output "rds_address" {
  description = "Hostname of the RDS instance (without port)."
  value       = var.enable_rds ? aws_db_instance.postgresql[0].address : null
}

output "rds_port" {
  description = "Port of the RDS instance."
  value       = var.enable_rds ? aws_db_instance.postgresql[0].port : null
}

output "rds_database_name" {
  description = "Name of the initial database."
  value       = var.enable_rds ? aws_db_instance.postgresql[0].db_name : null
}

output "rds_username" {
  description = "Master username for the RDS instance."
  value       = var.enable_rds ? aws_db_instance.postgresql[0].username : null
}

output "rds_password" {
  description = "Master password for the RDS instance. Stored in Terraform state - protect accordingly."
  value       = var.enable_rds ? random_password.db_password[0].result : null
  sensitive   = true
}

output "rds_identifier" {
  description = "Identifier of the RDS instance."
  value       = var.enable_rds ? aws_db_instance.postgresql[0].identifier : null
}

# Connection information output (for reference only - excludes password)
output "database_connection_info" {
  description = "Database connection information for application configuration. Password must be retrieved separately."
  value = var.enable_rds ? {
    host     = aws_db_instance.postgresql[0].address
    port     = aws_db_instance.postgresql[0].port
    database = aws_db_instance.postgresql[0].db_name
    username = aws_db_instance.postgresql[0].username
  } : null
}

# SSM access information
output "ssm_connection_command" {
  description = "AWS CLI command to connect to the EC2 instance via SSM Session Manager."
  value       = "aws ssm start-session --target ${aws_instance.application.id} --region ${var.aws_region}"
}
