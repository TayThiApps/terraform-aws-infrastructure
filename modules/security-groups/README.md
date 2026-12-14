# Security Groups Module

Reusable security group definitions for EC2 instances.

## Resources Created

- **Private Instance Security Group:** Security group for private EC2 instances with least-privilege rules

## Security Rules

### Ingress (Inbound)

| Rule | Protocol | Port | Source | Purpose |
|------|----------|------|--------|---------|
| ICMP from VPC | icmp | -1 | VPC CIDR | Ping within VPC |
| ICMP from peer VPC | icmp | -1 | Peer VPC CIDR | Ping across VPCs |
| SSH from VPC | tcp | 22 | VPC CIDR | SSH from within VPC only |

### Egress (Outbound)

| Rule | Protocol | Port | Destination | Purpose |
|------|----------|------|-------------|---------|
| HTTPS to internet | tcp | 443 | 0.0.0.0/0 | Systems Manager, yum updates |
| All to VPC | all | all | VPC CIDR | Full access within VPC |
| All to peer VPC | all | all | Peer VPC CIDR | Full access to peer VPC |

## Usage

```hcl
module "security_groups_vpc_a" {
  source = "./modules/security-groups"

  vpc_id        = module.networking.vpc_id
  vpc_cidr      = var.vpc_cidr
  peer_vpc_cidr = var.vpc_b_cidr
  name_prefix   = local.vpc_a_name
  tags          = local.common_tags
}
```

## Inputs

| Name | Type | Description | Required |
|------|------|-------------|----------|
| vpc_id | string | VPC ID where security groups will be created | yes |
| vpc_cidr | string | CIDR block of the VPC | yes |
| peer_vpc_cidr | string | CIDR block of the peer VPC | yes |
| name_prefix | string | Prefix for security group names | yes |
| tags | map(string) | Common tags | no |

## Outputs

| Name | Description |
|------|-------------|
| private_instance_sg_id | ID of the private instance security group |
| private_instance_sg_name | Name of the private instance security group |

## Security Considerations

- **No public SSH access:** SSH is only allowed from within the VPC CIDR
- **HTTPS egress:** Required for Systems Manager and package updates
- **Cross-VPC communication:** Enabled via peer VPC CIDR rules
- **Least privilege:** Only necessary ports and protocols are allowed
