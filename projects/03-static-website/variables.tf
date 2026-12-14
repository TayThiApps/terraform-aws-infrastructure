variable "aws_region" {
  description = "AWS region for S3 bucket. CloudFront is global."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project identifier used in resource naming."
  type        = string
  default     = "static-website"
}

variable "environment" {
  description = "Deployment environment."
  type        = string
  default     = "prod"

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

variable "additional_tags" {
  description = "Additional tags to apply to supported resources."
  type        = map(string)
  default     = {}
}
