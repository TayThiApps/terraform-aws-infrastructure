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

# VPC B outputs for Project 1
output "vpc_b_id" {
  description = "ID of VPC B."
  value       = module.networking_vpc_b.vpc_id
}

output "vpc_b_cidr" {
  description = "CIDR block of VPC B."
  value       = module.networking_vpc_b.vpc_cidr
}

output "vpc_b_public_subnet_ids" {
  description = "IDs of VPC B public subnets."
  value       = module.networking_vpc_b.public_subnet_ids
}

output "vpc_b_private_subnet_ids" {
  description = "IDs of VPC B private subnets."
  value       = module.networking_vpc_b.private_subnet_ids
}

output "vpc_b_internet_gateway_id" {
  description = "ID of VPC B Internet Gateway."
  value       = module.networking_vpc_b.internet_gateway_id
}

output "vpc_b_public_route_table_id" {
  description = "ID of VPC B public route table."
  value       = module.networking_vpc_b.public_route_table_id
}

output "vpc_b_private_route_table_ids" {
  description = "IDs of VPC B private route tables."
  value       = module.networking_vpc_b.private_route_table_ids
}

# VPC Peering outputs
output "vpc_peering_connection_id" {
  description = "ID of the VPC peering connection between VPC A and VPC B."
  value       = aws_vpc_peering_connection.vpc_a_to_vpc_b.id
}

output "vpc_peering_status" {
  description = "Status of the VPC peering connection."
  value       = aws_vpc_peering_connection.vpc_a_to_vpc_b.accept_status
}

# Security Group outputs
output "vpc_a_private_instance_sg_id" {
  description = "ID of VPC A private instance security group."
  value       = module.security_groups_vpc_a.private_instance_sg_id
}

output "vpc_b_private_instance_sg_id" {
  description = "ID of VPC B private instance security group."
  value       = module.security_groups_vpc_b.private_instance_sg_id
}

# IAM outputs
output "instance_role_arn" {
  description = "ARN of the EC2 instance IAM role."
  value       = module.instance_role.role_arn
}

output "instance_profile_name" {
  description = "Name of the EC2 instance profile."
  value       = module.instance_role.instance_profile_name
}

# EC2 Instance outputs
output "instance_a_id" {
  description = "ID of EC2 instance A."
  value       = aws_instance.instance_a.id
}

output "instance_a_private_ip" {
  description = "Private IP address of instance A."
  value       = aws_instance.instance_a.private_ip
}

output "instance_a_public_ip" {
  description = "Public IP address of instance A."
  value       = aws_instance.instance_a.public_ip
}

output "instance_b_id" {
  description = "ID of EC2 instance B."
  value       = aws_instance.instance_b.id
}

output "instance_b_private_ip" {
  description = "Private IP address of instance B."
  value       = aws_instance.instance_b.private_ip
}

output "instance_b_public_ip" {
  description = "Public IP address of instance B."
  value       = aws_instance.instance_b.public_ip
}

output "ami_id" {
  description = "AMI ID used for both instances."
  value       = data.aws_ami.amazon_linux_2023.id
}
