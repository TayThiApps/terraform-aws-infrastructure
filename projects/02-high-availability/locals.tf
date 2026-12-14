locals {
  name_prefix = lower(join("-", [
    var.company_code,
    var.project_name,
    var.environment
  ]))

  # Resource names
  vpc_name             = "${local.name_prefix}-vpc"
  alb_name             = "${local.name_prefix}-alb"
  target_group_name    = "${local.name_prefix}-tg"
  asg_name             = "${local.name_prefix}-asg"
  launch_template_name = "${local.name_prefix}-lt"
  instance_role_name   = "${local.name_prefix}-ec2-role"

  common_tags = merge(
    {
      Company     = var.company_name
      CompanyCode = var.company_code
      Project     = var.project_name
      Environment = var.environment
      Owner       = var.owner
      ManagedBy   = "Terraform"
    },
    var.additional_tags
  )
}
