# -----------------------------------------------------------------------------
# IAM Role for EC2 - SSM Session Manager Access Only
# -----------------------------------------------------------------------------
# Uses the shared iam-instance-role module which provides:
# - IAM role with ec2.amazonaws.com trust policy
# - AmazonSSMManagedInstanceCore managed policy attachment
# - Instance profile for EC2
#
# No additional permissions are granted. EBS and S3 operations are executed
# from the operator's workstation using AWS CLI, not from the EC2 instance.
# -----------------------------------------------------------------------------

module "ec2_role" {
  source = "../../modules/iam-instance-role"
  count  = var.enable_ec2 ? 1 : 0

  role_name = "${local.name_prefix}-ec2-ssm"
  tags      = local.common_tags
}
