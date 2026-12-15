variable "aws_region" {
  description = "AWS region where the infrastructure will be deployed."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project identifier used in resource naming and tags."
  type        = string
  default     = "private-database"
}

variable "environment" {
  description = "Deployment environment."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be dev, staging, or prod."
  }
}

variable "company_name" {
  description = "Company or organization name."
  type        = string

  validation {
    condition     = length(trimspace(var.company_name)) > 0
    error_message = "Company name cannot be empty."
  }
}

variable "company_code" {
  description = "Short identifier used in resource naming."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,6}[a-z0-9]$", var.company_code))
    error_message = "Company code must contain 2-8 lowercase letters, numbers, or hyphens, and start and end with an alphanumeric character."
  }
}

variable "owner" {
  description = "Team or person responsible for the infrastructure."
  type        = string
  default     = "cloud-team"
}

# Networking
variable "vpc_cidr" {
  description = "IPv4 CIDR range for the VPC."
  type        = string
  default     = "10.40.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid IPv4 CIDR block."
  }
}

variable "public_subnet_cidr" {
  description = "IPv4 CIDR range for the public subnet (AZ-A) hosting the NAT Gateway."
  type        = string
  default     = "10.40.0.0/24"

  validation {
    condition     = can(cidrhost(var.public_subnet_cidr, 0))
    error_message = "public_subnet_cidr must be a valid IPv4 CIDR block."
  }
}

variable "application_subnet_cidr" {
  description = "IPv4 CIDR range for the private application subnet (AZ-A)."
  type        = string
  default     = "10.40.1.0/24"

  validation {
    condition     = can(cidrhost(var.application_subnet_cidr, 0))
    error_message = "application_subnet_cidr must be a valid IPv4 CIDR block."
  }
}

variable "database_subnet_cidrs" {
  description = "IPv4 CIDR ranges for private database subnets (AZ-A and AZ-B for RDS subnet group). Must be exactly two distinct CIDRs."
  type        = list(string)
  default     = ["10.40.10.0/24", "10.40.11.0/24"]

  validation {
    condition     = length(var.database_subnet_cidrs) == 2
    error_message = "Exactly two database subnet CIDRs are required for the RDS subnet group."
  }

  validation {
    condition     = can(cidrhost(var.database_subnet_cidrs[0], 0)) && can(cidrhost(var.database_subnet_cidrs[1], 0))
    error_message = "Both database subnet CIDRs must be valid IPv4 CIDR blocks."
  }

  validation {
    condition     = var.database_subnet_cidrs[0] != var.database_subnet_cidrs[1]
    error_message = "Database subnet CIDRs must be distinct."
  }
}

# EC2
variable "instance_type" {
  description = "EC2 instance type for the application server."
  type        = string
  default     = "t3.micro"
}

# RDS
variable "enable_rds" {
  description = "Whether to create the RDS PostgreSQL instance. Set to false to deploy only networking and EC2."
  type        = bool
  default     = false
}

variable "db_instance_class" {
  description = "RDS instance class. db.t4g.micro may be eligible under the 12-month AWS Free Tier promotional offer; verify account eligibility."
  type        = string
  default     = "db.t4g.micro"
}

variable "db_allocated_storage" {
  description = "Allocated storage in GB. 20GB may be eligible under the 12-month AWS Free Tier promotional offer; verify account eligibility."
  type        = number
  default     = 20

  validation {
    condition     = var.db_allocated_storage >= 20 && var.db_allocated_storage <= 100
    error_message = "Allocated storage must be between 20 and 100 GB."
  }
}

variable "db_engine_version" {
  description = "PostgreSQL major version. Version 16 is supported by RDS and db.t4g.micro."
  type        = string
  default     = "16"
}

variable "db_name" {
  description = "Name of the initial database to create."
  type        = string
  default     = "appdb"

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9_]{0,62}$", var.db_name))
    error_message = "Database name must start with a letter and contain only alphanumeric characters and underscores."
  }
}

variable "db_username" {
  description = "Master username for the RDS instance."
  type        = string
  default     = "dbadmin"

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9_]{0,62}$", var.db_username))
    error_message = "Username must start with a letter and contain only alphanumeric characters and underscores."
  }
}

variable "db_backup_retention_period" {
  description = "Number of days to retain automated backups. Set to 0 to disable."
  type        = number
  default     = 7

  validation {
    condition     = var.db_backup_retention_period >= 0 && var.db_backup_retention_period <= 35
    error_message = "Backup retention period must be between 0 and 35 days."
  }
}

variable "db_deletion_protection" {
  description = "Whether deletion protection is enabled on the RDS instance."
  type        = bool
  default     = false
}

variable "db_skip_final_snapshot" {
  description = "Whether to skip the final snapshot when deleting the RDS instance."
  type        = bool
  default     = true
}
