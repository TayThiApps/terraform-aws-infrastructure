# Terraform AWS Infrastructure Portfolio

A collection of modular AWS Infrastructure as Code projects built with Terraform. The portfolio demonstrates cloud architecture patterns, reusable infrastructure modules, security best practices, operational validation, and cost-conscious deployment practices.

**Portfolio status:** All five projects have been successfully deployed, tested, documented, and cleaned up. Temporary AWS resources were destroyed after validation to minimize ongoing costs. Terraform configurations, automation scripts, documentation, and validation evidence are preserved in this repository.

## Projects

| Project | Description | Status |
|---------|-------------|--------|
| [01 - Multi-VPC Networking](projects/01-multi-vpc-networking/) | Two VPCs connected through VPC Peering, with public and private subnets across Availability Zones, EC2 instances, Systems Manager access, and verified cross-VPC connectivity | ✅ Completed · Deployed · Validated · Destroyed |
| [02 - High Availability](projects/02-high-availability/) | Multi-AZ web architecture using an Application Load Balancer and Auto Scaling Group, including health checks and a validated automatic instance-replacement test | ✅ Completed · Deployed · Validated · Destroyed |
| [03 - Static Website](projects/03-static-website/) | Private Amazon S3 website origin delivered through Amazon CloudFront with Origin Access Control (OAC), HTTPS, and verified HTTP 200 and cache HIT responses | ✅ Completed · Deployed · Validated · Destroyed |
| [04 - Private Database](projects/04-private-database/) | Private Amazon RDS for PostgreSQL infrastructure with EC2 access through Systems Manager Session Manager and verified database connectivity using SQL queries | ✅ Completed · Deployed · Validated · Destroyed |
| [05 - Backup & Disaster Recovery](projects/05-backup-disaster-recovery/) | Two recovery demonstrations using EBS snapshots and S3 Versioning, with SHA256 integrity verification, measured recovery metrics, and cleanup validation | ✅ Completed · Deployed · Validated · Destroyed |

## Portfolio Validation Highlights

The projects were deployed to AWS and validated using Terraform, AWS CLI, Systems Manager, application-level checks, and AWS Console evidence. Temporary resources were removed after each validation run.

| Project | Validation highlights |
|---------|-----------------------|
| **01 - Multi-VPC Networking** | VPC Peering and bidirectional connectivity verified with ICMP tests between EC2 instances in separate VPCs. |
| **02 - High Availability** | Application Load Balancer health checks and Auto Scaling self-healing validated by terminating an EC2 instance and confirming replacement. |
| **03 - Static Website** | CloudFront HTTPS delivery returned HTTP 200; repeated requests demonstrated a CloudFront cache HIT. The S3 origin remained private behind OAC. |
| **04 - Private Database** | EC2-to-RDS PostgreSQL connectivity verified from a private application environment using SQL queries over private networking. |
| **05 - Backup & Disaster Recovery** | EBS snapshot recovery and S3 object-version recovery both passed SHA256 integrity checks. The EBS test measured 38-second RPO and 38-second RTO; the S3 test measured a 4-second RTO. These are results from individual lab runs, not production service-level guarantees. |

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
│   ├── 02-high-availability/         # ✅ Completed
│   ├── 03-static-website/            # ✅ Completed
│   ├── 04-private-database/          # ✅ Completed
│   └── 05-backup-disaster-recovery/  # ✅ Completed
├── .gitignore
└── README.md
```

## Shared Modules

Reusable Terraform modules are maintained in the top-level `/modules/` directory and referenced by projects using relative paths:

| Module | Purpose |
|--------|---------|
| `networking` | VPCs, subnets, Internet Gateways, and route tables |
| `security-groups` | Security groups with configurable ingress and egress rules |
| `iam-instance-role` | EC2 instance roles and Systems Manager permissions |
| `s3` | Secure S3 buckets with encryption, versioning, and access controls |

## Getting Started

Each project is self-contained with its own Terraform configuration, documentation, and local state. Navigate to the project directory you want to explore. For example:

```bash
cd projects/01-multi-vpc-networking
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your configuration
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan
```

Review the complete plan, resource changes, account permissions, and expected AWS charges before deploying any project. Follow the project-specific README for its variables, deployment sequence, validation steps, and cleanup procedure.

## Prerequisites

- Terraform CLI 1.8 or later (check the version constraint in each project).
- AWS CLI configured with an approved credential method.
- An AWS account and IAM permissions for the resources in the selected project.
- Additional tools may be required by individual projects; see their README files.

## CI/CD

GitHub Actions automatically runs Terraform formatting and configuration validation checks for pushes and pull requests.

The validation workflow does not deploy infrastructure and does not require AWS credentials.

## Security

This repository follows security-conscious infrastructure practices:

- No credentials, access keys, or secrets are committed.
- `.gitignore` excludes Terraform state files, real `terraform.tfvars` files, and local Terraform working directories.
- Example variable files (`terraform.tfvars.example`) are provided for configuration.
- `.terraform.lock.hcl` provider lock files are version-controlled.
- Projects use least-privilege IAM patterns and secure access methods such as Systems Manager Session Manager where applicable.
- Review each project's security model and Terraform plan before deployment.

## Cost and Resource Lifecycle

The portfolio uses real AWS deployments for validation, but the temporary infrastructure has been destroyed after testing. The repository contains the configurations and evidence; it does not represent currently running infrastructure.

AWS charges depend on region, service usage, deployment duration, account eligibility, and applicable credits. Review current AWS pricing and account budgets before deploying. Deploy only for the time required to test, and follow each project's cleanup instructions to remove billable resources.

---

**Portfolio status:** 5/5 projects completed. All five projects have been deployed, tested, validated, documented, and destroyed after validation. The repository preserves the Terraform code, shared modules, scripts, documentation, and evidence for review and redeployment.
