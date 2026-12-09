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

variable "bucket_name" {
  description = "Globally unique name for the private S3 application bucket."
  type        = string

  validation {
    condition = (
      length(var.bucket_name) >= 3 &&
      length(var.bucket_name) <= 63 &&
      can(regex("^[a-z0-9][a-z0-9.-]*[a-z0-9]$", var.bucket_name))
    )
    error_message = "bucket_name must be 3-63 characters, lowercase, and use only letters, numbers, dots, and hyphens; it must start and end with a letter or number."
  }
}

variable "additional_tags" {
  description = "Additional tags to apply to supported resources."
  type        = map(string)
  default     = {}
}
