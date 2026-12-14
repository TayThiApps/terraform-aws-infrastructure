# S3 outputs
output "bucket_name" {
  description = "Name of the S3 bucket."
  value       = aws_s3_bucket.website.id
}

output "bucket_arn" {
  description = "ARN of the S3 bucket."
  value       = aws_s3_bucket.website.arn
}

output "bucket_regional_domain_name" {
  description = "Regional domain name of the S3 bucket."
  value       = aws_s3_bucket.website.bucket_regional_domain_name
}

# CloudFront outputs
output "cloudfront_distribution_id" {
  description = "ID of the CloudFront distribution."
  value       = aws_cloudfront_distribution.website.id
}

output "cloudfront_distribution_arn" {
  description = "ARN of the CloudFront distribution."
  value       = aws_cloudfront_distribution.website.arn
}

output "cloudfront_domain_name" {
  description = "Domain name of the CloudFront distribution."
  value       = aws_cloudfront_distribution.website.domain_name
}

output "website_url" {
  description = "HTTPS URL to access the website via CloudFront."
  value       = format("https://%s", aws_cloudfront_distribution.website.domain_name)
}

# Origin Access Control
output "origin_access_control_id" {
  description = "ID of the Origin Access Control."
  value       = aws_cloudfront_origin_access_control.website.id
}
