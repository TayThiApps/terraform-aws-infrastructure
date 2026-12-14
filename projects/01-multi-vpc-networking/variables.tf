variable "aws_region" {
  description = "AWS region where the infrastructure will be deployed."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project identifier used in resource tags."
  type        = string
  default     = "terraform-aws-infrastructure"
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

variable "vpc_cidr" {
  description = "IPv4 CIDR range for the VPC."
  type        = string
  default     = "10.10.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "IPv4 CIDR ranges for the two public subnets."
  type        = list(string)
  default     = ["10.10.0.0/24", "10.10.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "IPv4 CIDR ranges for the two private subnets."
  type        = list(string)
  default     = ["10.10.1.0/24", "10.10.3.0/24"]
}

variable "additional_tags" {
  description = "Additional tags to apply to supported resources."
  type        = map(string)
  default     = {}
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
    condition     = can(regex("^[a-z0-9]([a-z0-9-]{0,6}[a-z0-9])$", var.company_code))
    error_message = "Company code must contain 2-8 lowercase letters, numbers, or hyphens, and start and end with an alphanumeric character."
  }
}

variable "owner" {
  description = "Team or person responsible for the infrastructure."
  type        = string
  default     = "cloud-team"
}

# VPC B variables for Project 1
variable "vpc_b_cidr" {
  description = "IPv4 CIDR range for VPC B."
  type        = string
  default     = "10.20.0.0/16"
}

variable "vpc_b_public_subnet_cidrs" {
  description = "IPv4 CIDR ranges for the two public subnets in VPC B."
  type        = list(string)
  default     = ["10.20.0.0/24", "10.20.2.0/24"]
}

variable "vpc_b_private_subnet_cidrs" {
  description = "IPv4 CIDR ranges for the two private subnets in VPC B."
  type        = list(string)
  default     = ["10.20.1.0/24", "10.20.3.0/24"]
}

# EC2 instance variables
variable "instance_type" {
  description = "EC2 instance type for both instances."
  type        = string
  default     = "t4g.nano"
}

variable "enable_detailed_monitoring" {
  description = "Enable detailed CloudWatch monitoring for EC2 instances."
  type        = bool
  default     = false
}