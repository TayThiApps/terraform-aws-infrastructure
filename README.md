# Terraform AWS Infrastructure Portfolio

A collection of modular AWS Infrastructure as Code projects built with Terraform, demonstrating cloud architecture patterns, security best practices, and cost-optimized designs.

## Projects

| Project | Description | Status |
|---------|-------------|--------|
| [01 - Multi-VPC Networking](projects/01-multi-vpc-networking/) | Two VPCs with VPC Peering, EC2 instances, Systems Manager access, and cross-VPC connectivity | ✅ Completed |
| [02 - High Availability](projects/02-high-availability/) | Load-balanced, auto-scaling architecture across multiple Availability Zones | 📋 Planned |
| [03 - Static Website](projects/03-static-website/) | S3 static website hosting with CloudFront CDN and Route 53 DNS | 📋 Planned |
| [04 - Private Database](projects/04-private-database/) | RDS in private subnets with secure access patterns | 📋 Planned |
| [05 - Backup & Disaster Recovery](projects/05-backup-disaster-recovery/) | Automated backup strategies and cross-region replication | 📋 Planned |

## Repository Structure

```text
terraform-aws-infrastructure/
├── .github/
│   └── workflows/
│       └── terraform-ci.yml          # CI validation for all projects
├── modules/                          # Shared reusable Terraform modules
│   ├── iam-instance-role/
│   ├── networking/
│   ├── s3/
│   └── security-groups/
├── projects/
│   ├── 01-multi-vpc-networking/      # ✅ Completed
│   ├── 02-high-availability/         # 📋 Planned
│   ├── 03-static-website/            # 📋 Planned
│   ├── 04-private-database/          # 📋 Planned
│   └── 05-backup-disaster-recovery/  # 📋 Planned
├── .gitignore
└── README.md
```

## Shared Modules

Reusable Terraform modules are maintained in the top-level `/modules/` directory and referenced by projects using relative paths:

| Module | Purpose |
|--------|---------|
| `networking` | VPC, subnets, Internet Gateway, route tables |
| `security-groups` | Security group with configurable rules |
| `iam-instance-role` | IAM instance role with SSM permissions |
| `s3` | Secure S3 bucket with encryption and access controls |

## Getting Started

Each project is self-contained with its own Terraform configuration, documentation, and state. Navigate to a project directory to get started:

```bash
cd projects/01-multi-vpc-networking
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your configuration
terraform init
terraform plan
```

## Prerequisites

- Terraform CLI 1.8 or later
- AWS CLI configured with appropriate credentials
- AWS account with permissions for the resources in each project

## CI/CD

GitHub Actions automatically validates Terraform formatting and configuration for all projects on push and pull request.

## Security

This repository follows security best practices:

- No credentials or secrets in code
- `.gitignore` excludes state files, tfvars, and sensitive data
- Each project uses local state by default (remote state is a future enhancement)

---

**Portfolio status:** Active development. Project 1 completed and validated.
