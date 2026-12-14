# IAM Instance Role Module

Creates an IAM role and instance profile for EC2 instances with Systems Manager access.

## Resources Created

- **IAM Role:** Role that EC2 instances can assume
- **IAM Role Policy Attachment:** Attaches AmazonSSMManagedInstanceCore managed policy
- **IAM Instance Profile:** Profile that can be attached to EC2 instances

## Permissions

The role includes the **AmazonSSMManagedInstanceCore** AWS managed policy, which provides:

- Systems Manager Session Manager access
- Systems Manager Run Command access
- Systems Manager Patch Manager access
- CloudWatch Logs integration for session logging
- SSM Agent registration and management

## Usage

```hcl
module "instance_role" {
  source = "./modules/iam-instance-role"

  role_name = "${local.name_prefix}-ec2-role"
  tags      = local.common_tags
}
```

## Inputs

| Name | Type | Description | Required |
|------|------|-------------|----------|
| role_name | string | Name of the IAM role | yes |
| tags | map(string) | Common tags | no |

## Outputs

| Name | Description |
|------|-------------|
| role_arn | ARN of the IAM role |
| role_name | Name of the IAM role |
| instance_profile_name | Name of the instance profile |
| instance_profile_arn | ARN of the instance profile |

## Security Considerations

- **Least privilege:** Only includes permissions required for Systems Manager
- **No S3 access:** Add separate policies if instances need S3 access
- **Session logging:** Session Manager activities can be logged to CloudWatch
- **No SSH keys required:** Session Manager provides secure, audited access
