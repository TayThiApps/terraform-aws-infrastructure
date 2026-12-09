# AWS Infrastructure with Terraform

A modular and reusable AWS Infrastructure as Code project built with Terraform.

This project demonstrates the design, deployment and validation of a foundational AWS network architecture across multiple Availability Zones, combined with secure S3 storage and centralized company configuration.

The infrastructure is deployed in AWS and its main networking and storage security configurations have been verified against live AWS resources.

> **Project scope:** Deployed portfolio project and foundational infrastructure baseline. This is not a production-ready platform. Application workloads, traffic testing, failover testing and remote Terraform state are outside the current scope.

## Architecture Overview

The infrastructure consists of one VPC distributed across two Availability Zones, four subnets, an Internet Gateway, three custom route tables and a private S3 application bucket.

![AWS VPC Resource Map](docs/screenshots/01-vpc-resource-map.png)

### Deployment Summary

| Component | Implementation |
|---|---|
| Cloud provider | Amazon Web Services |
| AWS Region | `us-east-1` |
| Infrastructure as Code | Terraform |
| Networking | 1 VPC across 2 Availability Zones |
| Subnets | 2 public + 2 private |
| Internet connectivity | Internet Gateway |
| Routing | 1 shared public + 2 private route tables |
| Storage | Private Amazon S3 bucket |
| Encryption | SSE-S3 (AES-256) |
| State management | Local Terraform state |

**Deployment results:**

- 19 resources created.
- 0 resources changed.
- 0 resources destroyed.
- Subsequent `terraform plan`: No changes.

## Key Features

### 1. Modular AWS Networking

The reusable networking module provisions:

- One VPC with DNS support and DNS hostnames enabled.
- Two Availability Zones, selected automatically from the first two available AZs in the configured region.
- Two public subnets, one per Availability Zone.
- Two private subnets, one per Availability Zone.
- One Internet Gateway.
- One shared public route table.
- Two independent private route tables.
- Four subnet-to-route-table associations.

**Subnet distribution:**

| Availability Zone | Subnet | CIDR |
|---|---|---|
| `us-east-1a` | Public 1 | `10.10.0.0/24` |
| `us-east-1a` | Private 1 | `10.10.1.0/24` |
| `us-east-1b` | Public 2 | `10.10.2.0/24` |
| `us-east-1b` | Private 2 | `10.10.3.0/24` |

Public subnets share a default route (`0.0.0.0/0`) to the Internet Gateway.

Each private subnet has its own route table containing only the VPC local route. No NAT Gateway or default internet route is configured.

### 2. Secure S3 Storage

The reusable S3 module provisions a private application bucket with:

- S3 Block Public Access enabled (all four settings).
- Server-side encryption using AES-256.
- Bucket versioning enabled.
- Bucket-owner-enforced object ownership (`BucketOwnerEnforced`).
- ACLs disabled.
- A bucket policy denying requests that do not use secure transport (TLS).

The bucket name is generated automatically using the company code, project name, environment and AWS account ID.

### 3. Centralized Company Configuration

The project uses Terraform variables and locals to centralize organization and project configuration.

The following values can be customized through `terraform.tfvars`:

| Variable | Purpose |
|---|---|
| `company_name` | Company or organization name |
| `company_code` | Short company identifier |
| `owner` | Responsible team or owner |
| `project_name` | Project identifier |
| `environment` | Deployment environment |
| `aws_region` | AWS deployment region |

Terraform automatically generates:

- A common resource naming prefix.
- S3 bucket names.
- Common resource tags.

The same infrastructure modules can be reused with different organization configurations without changing their internal resource definitions.

## Architecture and Validation Evidence

The deployed AWS infrastructure was inspected using Terraform CLI, AWS CLI and the AWS Management Console.

The following evidence is available:

| Evidence | Description |
|---|---|
| [VPC Resource Map](docs/screenshots/01-vpc-resource-map.png) | VPC, Availability Zones, subnets and routing layout |
| [Public Route Table](docs/screenshots/02-public-route-table.png) | Two public subnet associations and Internet Gateway route |
| [Private Route Table AZ 1](docs/screenshots/03-private-route-table-az1.png) | Private subnet routing in AZ 1 |
| [Private Route Table AZ 2](docs/screenshots/04-private-route-table-az2.png) | Private subnet routing in AZ 2 |
| [S3 TLS Policy](docs/screenshots/05-s3-tls-bucket-policy.png) | Bucket policy denying insecure transport |
| [S3 Block Public Access](docs/screenshots/06-s3-block-public-access.png) | All four public access block settings enabled |
| [S3 Versioning](docs/screenshots/07-s3-versioning.png) | Bucket versioning enabled |
| [S3 Encryption](docs/screenshots/08-s3-default-encryption.png) | SSE-S3 with AES-256 |
| [S3 Object Ownership](docs/screenshots/09-s3-object-ownership.png) | BucketOwnerEnforced and ACLs disabled |

**Full validation report:** [Infrastructure Validation and Evidence](docs/validation.md)

Additional technical documentation:

- [Architecture and Design Decisions](docs/architecture.md)
- [Terraform State Management](docs/state-management.md)

## Engineering Decisions

The project demonstrates several infrastructure design decisions:

**Multi-AZ network layout**

The VPC spans two Availability Zones, providing separate subnet placement and independent private routing tables.

**Shared public routing**

Both public subnets use one shared route table, avoiding unnecessary route table duplication.

**Independent private routing**

Each private subnet has its own route table, allowing future per-AZ routing and NAT configurations.

**Cost-conscious design**

No NAT Gateways, EC2 instances or container workloads are deployed in the current baseline. This avoids unnecessary compute and NAT Gateway costs.

**Security-first S3 configuration**

The application bucket uses public access blocking, encryption, versioning, enforced ownership and TLS-only access.

**Reusable Terraform modules**

Networking and S3 are separate modules, while company configuration, naming and common tags are managed centrally.

## Repository Structure

```text
terraform-aws-infrastructure/
│
├── .github/
│   └── workflows/
│       └── terraform-ci.yml
│
├── docs/
│   ├── README.md
│   ├── architecture.md
│   ├── state-management.md
│   ├── validation.md
│   └── screenshots/
│       ├── 01-vpc-resource-map.png
│       ├── 02-public-route-table.png
│       ├── 03-private-route-table-az1.png
│       ├── 04-private-route-table-az2.png
│       ├── 05-s3-tls-bucket-policy.png
│       ├── 06-s3-block-public-access.png
│       ├── 07-s3-versioning.png
│       ├── 08-s3-default-encryption.png
│       └── 09-s3-object-ownership.png
│
├── modules/
│   ├── networking/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   │
│   └── s3/
│       ├── README.md
│       ├── main.tf
│       ├── outputs.tf
│       └── variables.tf
│
├── .gitignore
├── .terraform.lock.hcl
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
- An AWS identity with permissions to inspect the account and Availability Zones and create the VPC, networking resources and S3 bucket.

Never store AWS credentials, access keys, private keys or secrets in Terraform files or GitHub.

## Getting Started

### 1. Clone the repository

```bash
git clone https://github.com/TayThiApps/terraform-aws-infrastructure.git
cd terraform-aws-infrastructure
```

### 2. Create the local configuration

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

### 3. Authenticate to AWS

For example, using a configured AWS CLI profile:

```bash
aws sso login --profile YOUR_PROFILE
export AWS_PROFILE=YOUR_PROFILE
```

Use an approved credential method appropriate for your environment.

### 4. Initialize Terraform

```bash
terraform init
```

### 5. Format and validate

```bash
terraform fmt -check -recursive
terraform validate
```

### 6. Review the infrastructure plan

```bash
terraform plan
```

Review the complete plan, resource changes and expected AWS charges before deploying.

### 7. Deploy

Only after reviewing and explicitly approving the proposed changes:

```bash
terraform apply
```

Terraform will display the proposed changes and ask for confirmation before applying them.

## Terraform State Management

Terraform state is stored locally in this first iteration.

The S3 application bucket created by this project is **not** configured as the Terraform backend.

A dedicated remote-state design is documented as future work. See [docs/state-management.md](docs/state-management.md).

Never commit:

- `terraform.tfstate` or backup state files.
- Real `terraform.tfvars` files.
- AWS credentials or private keys.
- The `.terraform/` directory.

The `.terraform.lock.hcl` provider lock file should be version-controlled.

## CI Checks

GitHub Actions runs Terraform formatting and validation checks for pushes and pull requests.

The validation workflow does not deploy infrastructure and does not require AWS credentials.

## Cost Considerations

The current baseline avoids NAT Gateway hourly charges and compute costs because no EC2 instances or containers are included.

VPCs, subnets, route tables and Internet Gateways do not carry a direct hourly resource charge.

The S3 bucket can incur storage, request and data-transfer charges. Future public IPv4 addresses, compute workloads, NAT Gateways and other paid services may introduce additional costs.

Review AWS pricing, account budgets and available credits before deployment.

## Scope and Future Improvements

The following capabilities are outside the current implementation:

- EC2 or container workloads.
- Workload-specific security groups and network policies.
- AWS Systems Manager Session Manager access.
- NAT Gateway support.
- VPC endpoints.
- VPC Peering and Transit Gateway connectivity.
- Remote Terraform state and state locking.
- Separate and isolated state management for multiple environments.
- GitHub Actions deployment using OIDC.
- Monitoring, alarms and operational automation.
- Application-level connectivity and cross-AZ failover testing.

These features can be introduced as separate, reusable modules in future project iterations.

The current two-AZ design provides network segmentation across Availability Zones, but does not by itself demonstrate application high availability.

## Clean Up

Review the infrastructure, Terraform state and destruction plan before removing resources.

The S3 module intentionally uses `force_destroy = false`. Empty the application bucket before destroying the infrastructure if it contains objects.

```bash
terraform destroy
```

Review the destruction plan and expected consequences before confirming.

---

**Project status:** Successfully deployed and validated AWS infrastructure baseline, with reusable Terraform modules and documented implementation evidence.