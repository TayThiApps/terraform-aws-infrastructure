output "vpc_id" {
  description = "ID of the VPC."
  value       = module.networking.vpc_id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets."
  value       = module.networking.public_subnet_ids
}

output "private_subnet_ids" {
  description = "IDs of the private subnets."
  value       = module.networking.private_subnet_ids
}

output "application_bucket_name" {
  description = "Name of the private application S3 bucket."
  value       = module.application_bucket.bucket_name
}

output "application_bucket_arn" {
  description = "ARN of the private application S3 bucket."
  value       = module.application_bucket.bucket_arn
}
