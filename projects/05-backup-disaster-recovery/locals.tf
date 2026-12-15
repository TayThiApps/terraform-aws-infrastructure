locals {
  name_prefix = "${var.company_code}-${var.project_name}-${var.environment}"

  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    Company     = var.company_name
    Owner       = var.owner
    ManagedBy   = "terraform"
  }
}

# -----------------------------------------------------------------------------
# Data Sources
# -----------------------------------------------------------------------------

# Reference the existing default VPC
data "aws_vpc" "default" {
  id = var.vpc_id
}

# Reference the target subnet
data "aws_subnet" "public" {
  id = var.subnet_id
}

# Get current AWS account ID for unique S3 bucket naming
data "aws_caller_identity" "current" {}

# Get latest Amazon Linux 2023 ARM64 AMI for Graviton instances
data "aws_ami" "amazon_linux_2023_arm64" {
  count = var.enable_ec2 ? 1 : 0

  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-kernel-*-arm64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "architecture"
    values = ["arm64"]
  }
}
