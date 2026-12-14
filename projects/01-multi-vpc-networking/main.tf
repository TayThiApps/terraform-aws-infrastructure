data "aws_caller_identity" "current" {}

module "application_bucket" {
  source = "../../modules/s3"

  bucket_name = local.bucket_name
  tags        = local.common_tags
}
