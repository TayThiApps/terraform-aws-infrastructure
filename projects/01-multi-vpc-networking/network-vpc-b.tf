# VPC B - Project 1 (10.20.0.0/16)
# Second VPC using the reusable networking module

module "networking_vpc_b" {
  source = "../../modules/networking"

  name                 = local.vpc_b_name
  vpc_cidr             = var.vpc_b_cidr
  availability_zones   = slice(data.aws_availability_zones.available.names, 0, 2)
  public_subnet_cidrs  = var.vpc_b_public_subnet_cidrs
  private_subnet_cidrs = var.vpc_b_private_subnet_cidrs
  tags                 = local.common_tags
}
