locals {
  name_prefix = lower(join("-", [
    var.company_code,
    var.project_name,
    var.environment
  ]))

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