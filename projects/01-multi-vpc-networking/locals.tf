locals {
  name_prefix = lower(join("-", [
    var.company_code,
    var.project_name,
    var.environment
  ]))

  # VPC identifiers for Project 1
  vpc_a_name = "${local.name_prefix}-vpc-a"
  vpc_b_name = "${local.name_prefix}-vpc-b"

  # IAM role name
  instance_role_name = "${local.name_prefix}-ec2-role"

  # EC2 instance names
  instance_a_name = "${local.name_prefix}-instance-a"
  instance_b_name = "${local.name_prefix}-instance-b"

  bucket_name = "${local.name_prefix}-${data.aws_caller_identity.current.account_id}"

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