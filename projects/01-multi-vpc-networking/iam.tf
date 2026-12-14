# IAM Instance Role for EC2 instances
# Used by instances in both VPC A and VPC B
module "instance_role" {
  source = "../../modules/iam-instance-role"

  role_name = local.instance_role_name
  tags      = local.common_tags
}
