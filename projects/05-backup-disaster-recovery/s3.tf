# -----------------------------------------------------------------------------
# S3 Bucket for Versioning Recovery Testing
# -----------------------------------------------------------------------------
# Uses the shared s3 module which provides:
# - Versioning enabled
# - SSE-S3 (AES256) encryption
# - Public access block (all four settings)
# - TLS-only bucket policy
#
# Additional lifecycle configuration added for cost control.
# -----------------------------------------------------------------------------

module "backup_bucket" {
  source = "../../modules/s3"
  count  = var.enable_s3 ? 1 : 0

  bucket_name = "${local.name_prefix}-backup-${data.aws_caller_identity.current.account_id}"
  tags        = local.common_tags
}

# -----------------------------------------------------------------------------
# Lifecycle Configuration for Cost Control
# -----------------------------------------------------------------------------
# - Delete non-current versions after 7 days
# - Abort incomplete multipart uploads after 1 day
#
# This is a safety net, not the primary cleanup mechanism.
# Tests should clean up explicitly after completion.
# -----------------------------------------------------------------------------

resource "aws_s3_bucket_lifecycle_configuration" "backup" {
  count  = var.enable_s3 ? 1 : 0
  bucket = module.backup_bucket[0].bucket_name

  rule {
    id     = "cleanup-old-versions"
    status = "Enabled"

    noncurrent_version_expiration {
      noncurrent_days = 7
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}
