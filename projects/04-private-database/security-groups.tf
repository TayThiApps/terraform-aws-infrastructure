# EC2 Application Security Group
resource "aws_security_group" "ec2" {
  name_prefix = "${local.name_prefix}-ec2-"
  description = "Security group for EC2 application instance"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-ec2-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# EC2 egress: PostgreSQL to RDS security group
resource "aws_vpc_security_group_egress_rule" "ec2_postgresql_to_rds" {
  security_group_id = aws_security_group.ec2.id
  description       = "PostgreSQL to RDS"

  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.rds.id
}

# EC2 egress: HTTPS to internet via NAT Gateway (SSM, package updates)
# Amazon Linux 2023 dnf repositories use HTTPS by default
resource "aws_vpc_security_group_egress_rule" "ec2_https_to_internet" {
  security_group_id = aws_security_group.ec2.id
  description       = "HTTPS to internet via NAT for SSM and package updates"

  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443
  cidr_ipv4   = "0.0.0.0/0"
}

# EC2 egress: HTTPS to S3 Gateway Endpoint (via prefix list)
# Provides least-privilege S3 access without routing through NAT
resource "aws_vpc_security_group_egress_rule" "ec2_https_to_s3" {
  security_group_id = aws_security_group.ec2.id
  description       = "HTTPS to S3 via Gateway Endpoint"

  ip_protocol    = "tcp"
  from_port      = 443
  to_port        = 443
  prefix_list_id = aws_vpc_endpoint.s3.prefix_list_id
}

# RDS Security Group
resource "aws_security_group" "rds" {
  name_prefix = "${local.name_prefix}-rds-"
  description = "Security group for RDS PostgreSQL instance"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-rds-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# RDS ingress: PostgreSQL from EC2 security group only
resource "aws_vpc_security_group_ingress_rule" "rds_postgresql_from_ec2" {
  security_group_id = aws_security_group.rds.id
  description       = "PostgreSQL from EC2 application instance"

  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.ec2.id
}
