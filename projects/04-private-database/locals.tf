data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  name_prefix = "${var.company_code}-${var.project_name}-${var.environment}"

  # Use first two AZs in the region
  az_a = data.aws_availability_zones.available.names[0]
  az_b = data.aws_availability_zones.available.names[1]

  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    Company     = var.company_name
    Owner       = var.owner
    ManagedBy   = "terraform"
  }
}
