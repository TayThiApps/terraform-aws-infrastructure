# Security Groups for VPC A
module "security_groups_vpc_a" {
  source = "../../modules/security-groups"

  vpc_id        = module.networking.vpc_id
  vpc_cidr      = var.vpc_cidr
  peer_vpc_cidr = var.vpc_b_cidr
  name_prefix   = local.name_prefix
  tags          = local.common_tags
}

# Security Groups for VPC B
module "security_groups_vpc_b" {
  source = "../../modules/security-groups"

  vpc_id        = module.networking_vpc_b.vpc_id
  vpc_cidr      = var.vpc_b_cidr
  peer_vpc_cidr = var.vpc_cidr
  name_prefix   = local.vpc_b_name
  tags          = local.common_tags
}
