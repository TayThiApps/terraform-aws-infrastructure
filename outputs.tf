output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.main.id
}

output "public_subnet_id" {
  description = "ID of the public subnet."
  value       = aws_subnet.public.id
}

output "private_subnet_id" {
  description = "ID of the isolated private subnet."
  value       = aws_subnet.private.id
}

output "application_bucket_name" {
  description = "Name of the private application S3 bucket."
  value       = module.application_bucket.bucket_name
}

output "application_bucket_arn" {
  description = "ARN of the private application S3 bucket."
  value       = module.application_bucket.bucket_arn
}
