# Terraform AWS Infrastructure

A modular Infrastructure as Code project for building a secure AWS foundation using Terraform.

The project is designed as a reusable infrastructure template. Company details, project settings, resource naming and common tags are managed centrally through Terraform variables and locals.

**Current scope:** one VPC deployed across two Availability Zones, four subnets, Internet Gateway, route tables and a secure private S3 application bucket.

This is a portfolio and learning project, not a production-ready platform.

## Architecture

### Networking

- One VPC with DNS support and DNS hostnames enabled.
- Two Availability Zones, selected automatically from the first two available AZs in the configured AWS region.
- Two public subnets, one per AZ.
- Two private subnets, one per AZ.
- One Internet Gateway attached to the VPC.
- One shared public route table with a default route to the Internet Gateway.
- Two private route tables, one per AZ.
- Private subnets have no NAT Gateway or default internet route.
- NAT Gateway is not included in the current implementation.

### S3 application bucket

The S3 module creates a private application bucket with:

- S3 Block Public Access enabled.
- Bucket versioning enabled.
- Server-side encryption using AES-256.
- Bucket-owner-enforced object ownership.
- A bucket policy requiring secure transport (TLS).

The bucket name is generated automatically using the company code, project name, environment and AWS account ID.

### Company configuration and resource naming

The infrastructure is configured centrally through `terraform.tfvars`.

The following values control resource naming and common tags:

- `company_name`: company or organization name.
- `company_code`: short company identifier.
- `owner`: responsible team or owner.
- `project_name`: project identifier.
- `environment`: deployment environment.

Terraform generates a common resource name prefix and applies shared tags through `locals.tf`.

Changing the configuration does not require modifying the networking or S3 modules.

See [Architecture](architecture.md) for the architecture and current limitations.

## Repository layout

```text
.
├── .github/workflows/terraform-ci.yml
├── docs/
│   ├── README.md
│   ├── architecture.md
│   └── state-management.md
├── modules/
│   ├── networking/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   └── s3/
│       ├── README.md
│       ├── main.tf
│       ├── outputs.tf
│       └── variables.tf
├── .gitignore
├── locals.tf
├── main.tf
├── network.tf
├── outputs.tf
├── providers.tf
├── terraform.tfvars.example
├── variables.tf
└── versions.tf
```

## Prerequisites

- Terraform CLI 1.8 or later.
- AWS CLI configured with an approved credential method.
- An AWS identity with permissions to inspect the AWS account and Availability Zones and create the VPC, networking resources and S3 bucket.

Do not store AWS credentials, access keys or secrets in Terraform files or GitHub.

## Configuration

Clone the repository:

```bash
git clone https://github.com/TayThiApps/terraform-aws-infrastructure.git
cd terraform-aws-infrastructure
```

Create your local configuration file:

```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` with your organization and project details.

Example:

```hcl
company_name = "Example Corporation"
company_code = "example"
owner        = "Cloud Infrastructure Team"

aws_region   = "us-east-1"
project_name = "terraform-aws-infrastructure"
environment  = "dev"

vpc_cidr = "10.10.0.0/16"

public_subnet_cidrs = [
  "10.10.0.0/24",
  "10.10.2.0/24"
]

private_subnet_cidrs = [
  "10.10.1.0/24",
  "10.10.3.0/24"
]

additional_tags = {}
```

### Naming convention

Terraform generates a common resource name prefix using:

```text
company_code-project_name-environment
```

For example:

```text
example-terraform-aws-infrastructure-dev
```

Networking resources use this prefix for their names.

The S3 bucket name is generated using the prefix and AWS account ID:

```text
example-terraform-aws-infrastructure-dev-ACCOUNT_ID
```

The account ID suffix helps reduce the risk of global S3 bucket name collisions. Bucket names must still comply with S3 naming requirements and be available.

Keep company codes between 2 and 8 lowercase alphanumeric characters or hyphens, starting and ending with an alphanumeric character. Use short project names containing lowercase letters, numbers and hyphens to keep generated names valid.

Common resource tags are generated centrally. Additional tags can be supplied through `additional_tags`.

**Important:** `terraform.tfvars` contains local configuration and must never be committed to Git.

## Authentication

Authenticate to AWS outside the repository.

For example, using a configured AWS CLI profile:

```bash
aws sso login --profile YOUR_PROFILE
export AWS_PROFILE=YOUR_PROFILE
```

Use an approved credential method appropriate for your environment.

## Initialize, validate and review

Initialize Terraform:

```bash
terraform init
```

Check formatting:

```bash
terraform fmt -check -recursive
```

Validate the configuration:

```bash
terraform validate
```

Review the proposed infrastructure changes:

```bash
terraform plan
```

Review the complete plan and expected AWS charges before applying any changes.

Only deploy after explicitly approving the proposed changes:

```bash
terraform apply
```

## Outputs

The root configuration exposes:

- VPC ID.
- Public subnet IDs.
- Private subnet IDs.
- Application S3 bucket name.
- Application S3 bucket ARN.

These outputs allow other infrastructure components to consume the resources created by the modules.

## Important network behavior

Public subnets have a default route to the Internet Gateway and automatically assign public IPv4 addresses to compatible instances launched in them.

A route to an Internet Gateway does not automatically make a workload publicly accessible. Public IP addressing and security-group or network ACL rules must also permit the intended traffic.

Private subnets have their own route tables and no default route to the public internet.

No NAT Gateway is created. Workloads in private subnets therefore do not have default internet egress.

Add NAT Gateways or VPC endpoints only when required by a workload and after reviewing the associated cost and security implications.

## State management

Terraform state is stored locally in this first iteration.

The S3 application bucket created by the project is not configured as the Terraform backend.

See [State management](state-management.md) before introducing remote state or collaborating on deployments.

Never commit:

- Terraform state files (`.tfstate` and backups).
- Real `terraform.tfvars` files.
- AWS credentials or private keys.
- The `.terraform/` directory.

The `.terraform.lock.hcl` provider lock file should be version-controlled.

## CI checks

GitHub Actions runs Terraform formatting and validation checks for pushes and pull requests.

The validation workflow does not deploy infrastructure and does not require AWS credentials.

## Cost considerations

The current architecture avoids NAT Gateways, EC2 instances and other compute resources.

VPC networking components such as VPCs, subnets, route tables and Internet Gateways do not carry an hourly resource charge. S3 storage, requests and data transfer can still incur charges.

Review AWS pricing and your available credits before deployment.

## Deferred work

The following capabilities are outside the current project scope:

- EC2 workloads and secure remote administration using AWS Systems Manager Session Manager.
- NAT Gateway configuration.
- VPC Peering and Transit Gateway connectivity.
- Security groups and workload-specific network policies.
- Remote Terraform state and state locking.
- Separate and isolated state management for multiple environments.
- GitHub Actions deployment using OIDC.
- Monitoring, alarms and operational automation.

These features can be introduced as separate project iterations.

## Clean up

Review the infrastructure and state before destroying resources.

The S3 module intentionally uses `force_destroy = false`. Empty the application bucket before destroying the infrastructure if it contains objects.

```bash
terraform destroy
```

Review the destruction plan and expected consequences before confirming.