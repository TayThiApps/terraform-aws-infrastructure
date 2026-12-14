# IAM instance role for EC2 instances with Systems Manager access
module "instance_role" {
  source = "../../modules/iam-instance-role"

  role_name = local.instance_role_name
  tags      = local.common_tags
}
