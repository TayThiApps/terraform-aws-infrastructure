# -----------------------------------------------------------------------------
# EC2 Outputs
# -----------------------------------------------------------------------------

output "instance_id" {
  description = "ID of the EC2 instance."
  value       = var.enable_ec2 ? aws_instance.backup_test[0].id : null
}

output "instance_public_ip" {
  description = "Public IP of the EC2 instance. Note: Public IPv4 may incur charges."
  value       = var.enable_ec2 ? aws_instance.backup_test[0].public_ip : null
}

output "instance_availability_zone" {
  description = "Availability zone of the EC2 instance."
  value       = var.enable_ec2 ? aws_instance.backup_test[0].availability_zone : null
}

# -----------------------------------------------------------------------------
# EBS Outputs
# -----------------------------------------------------------------------------

output "data_volume_id" {
  description = "ID of the EBS data volume for snapshot testing."
  value       = var.enable_ec2 ? aws_ebs_volume.data[0].id : null
}

output "data_volume_size_gib" {
  description = "Size of the data volume in GiB."
  value       = var.enable_ec2 ? aws_ebs_volume.data[0].size : null
}

# -----------------------------------------------------------------------------
# S3 Outputs
# -----------------------------------------------------------------------------

output "s3_bucket_name" {
  description = "Name of the S3 bucket with versioning enabled."
  value       = var.enable_s3 ? module.backup_bucket[0].bucket_name : null
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket."
  value       = var.enable_s3 ? module.backup_bucket[0].bucket_arn : null
}

# -----------------------------------------------------------------------------
# Useful Commands
# -----------------------------------------------------------------------------

output "ssm_connect_command" {
  description = "AWS CLI command to connect to EC2 via SSM Session Manager."
  value       = var.enable_ec2 ? "aws ssm start-session --target ${aws_instance.backup_test[0].id} --region ${var.aws_region}" : null
}

output "ebs_create_snapshot_command" {
  description = "AWS CLI command to create an EBS snapshot of the data volume."
  value       = var.enable_ec2 ? "aws ec2 create-snapshot --volume-id ${aws_ebs_volume.data[0].id} --description 'Backup test' --tag-specifications 'ResourceType=snapshot,Tags=[{Key=Name,Value=${local.name_prefix}-snapshot},{Key=Purpose,Value=backup-testing}]' --region ${var.aws_region}" : null
}

output "s3_list_versions_command" {
  description = "AWS CLI command to list S3 object versions."
  value       = var.enable_s3 ? "aws s3api list-object-versions --bucket ${module.backup_bucket[0].bucket_name} --region ${var.aws_region}" : null
}

# -----------------------------------------------------------------------------
# Cost Warnings
# -----------------------------------------------------------------------------

output "cost_warnings" {
  description = "Important cost considerations. Review before deploying."
  value = {
    ec2_instance   = var.enable_ec2 ? "t4g.micro: Verify Free Tier eligibility in your AWS account" : "Not deployed"
    public_ipv4    = var.enable_ec2 ? "Public IPv4 may cost ~$0.005/hour if not covered by Free Tier" : "Not deployed"
    ebs_volumes    = var.enable_ec2 ? "gp3 storage: ~$0.08/GB-month if not covered by Free Tier" : "Not deployed"
    ebs_snapshots  = "Snapshots created during testing: ~$0.05/GB-month. Delete after testing."
    s3_storage     = var.enable_s3 ? "S3 Standard: ~$0.023/GB-month if not covered by Free Tier" : "Not deployed"
    recommendation = "Destroy all resources immediately after testing to minimize costs."
  }
}
