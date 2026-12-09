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

See [docs/architecture.md](docs/architecture.md) for the architecture and current limitations.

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
project_name = "terraform-aws-in