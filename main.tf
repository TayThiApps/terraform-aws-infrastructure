module "application_bucket" {
  source = "./modules/s3"

  bucket_name = var.bucket_name
  tags        = local.common_tags
}
