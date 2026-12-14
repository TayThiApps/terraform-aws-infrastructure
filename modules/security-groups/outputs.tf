output "private_instance_sg_id" {
  description = "ID of the security group for private EC2 instances."
  value       = aws_security_group.private_instance.id
}

output "private_instance_sg_name" {
  description = "Name of the security group for private EC2 instances."
  value       = aws_security_group.private_instance.name
}
