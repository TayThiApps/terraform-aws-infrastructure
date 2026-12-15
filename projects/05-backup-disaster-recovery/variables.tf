# -----------------------------------------------------------------------------
# General Configuration
# -----------------------------------------------------------------------------

variable "aws_region" {
  description = "AWS region for deployment."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project identifier used in resource naming."
  type        = string
  default     = "backup-dr"
}

variable "environment" {
  description = "Deployment environment."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be dev, staging, or prod."
  }
}

variable "company_name" {
  description = "Company or organization name for tagging."
  type        = string

  validation {
    condition     = length(trimspace(var.company_name)) > 0
    error_message = "Company name cannot be empty."
  }
}

variable "company_code" {
  description = "Short identifier (2-8 lowercase alphanumeric) used in resource naming."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,6}[a-z0-9]$", var.company_code))
    error_message = "Company code must be 2-8 lowercase letters, numbers, or hyphens, starting and ending with alphanumeric."
  }
}

variable "owner" {
  description = "Team or person responsible for the infrastructure."
  type        = string
  default     = "cloud-team"
}

# -----------------------------------------------------------------------------
# Feature Flags
# -----------------------------------------------------------------------------

variable "enable_ec2" {
  description = "Whether to create EC2 instance and EBS volume for backup testing. Set to false to deploy only S3."
  type        = bool
  default     = false
}

variable "enable_s3" {
  description = "Whether to create S3 bucket for versioning tests."
  type        = bool
  default     = false
}

# -----------------------------------------------------------------------------
# Default VPC Configuration
# -----------------------------------------------------------------------------

variable "vpc_id" {
  description = "ID of the existing default VPC."
  type        = string
  default     = "vpc-0272c009d3070bdfe"
}

variable "subnet_id" {
  description = "ID of the public subnet in us-east-1a with auto-assign public IP."
  type        = string
  default     = "subnet-00abfb439d6f71b3b"
}

# -----------------------------------------------------------------------------
# EC2 Configuration
# -----------------------------------------------------------------------------

variable "instance_type" {
  description = "EC2 instance type. t4g.micro is the smallest Graviton option."
  type        = string
  default     = "t4g.micro"
}

variable "root_volume_size" {
  description = "Size in GiB for the root EBS volume."
  type        = number
  default     = 8

  validation {
    condition     = var.root_volume_size >= 8 && var.root_volume_size <= 30
    error_message = "Root volume size must be between 8 and 30 GiB."
  }
}

variable "data_volume_size" {
  description = "Size in GiB for the additional EBS data volume used in backup testing."
  type        = number
  default     = 8

  validation {
    condition     = var.data_volume_size >= 1 && var.data_volume_size <= 30
    error_message = "Data volume size must be between 1 and 30 GiB."
  }
}
