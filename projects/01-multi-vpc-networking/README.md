# Project 1: Multi-VPC Networking with VPC Peering

## 🔧 Current Status

**Infrastructure State:** Currently not deployed (resources were previously deployed and validated, then destroyed to minimize costs)

**Project State:** Validated Terraform configuration with documented deployment history. Infrastructure is currently not deployed.

This project demonstrates infrastructure-as-code best practices with documented evidence of successful AWS deployment. The infrastructure can be deployed to your AWS account following the [Getting Started](#getting-started) guide.

---

A modular and reusable AWS Infrastructure as Code project built with Terraform.

This project demonstrates the design, deployment and validation of a foundational AWS network architecture across multiple Availability Zones, combined with secure S3 storage and centralized company configuration.

This project was successfully deployed to AWS, and its networking and storage security configurations were verified against live AWS resources. The infrastructure has since been destroyed to minimize costs, but the validation evidence and working Terraform modules are preserved in this repository.

> **Project scope:** Validated portfolio project demonstrating foundational infrastructure design. The infrastructure is currently not deployed but can be redeployed after reviewing the configuration and estimated costs. This project is not intended to be a production platform. Application workloads, traffic testing, failover testing and remote Terraform state are outside the current scope.

## Architecture Overview

The infrastructure demonstrates AWS multi-VPC networking with VPC Peering, connecting two VPCs across two Availability Zones. Each VPC includes public and private subnets, Internet Gateways, route tables, EC2 instances with Systems Manager access, and a private S3 application bucket.

![VPC A Details](docs/screenshots/01-vpc-a-details.png)
![VPC B Details](docs/screenshots/03-vpc-b-details.png)

### Deployment Summary

| Component | Implementation |
|---|---|
| Cloud provider | Amazon Web Services |
| AWS Region | `us-east-1` |
| Infrastructure as Code | Terraform |
| Networking | 2 VPCs across 2 Availability Zones each |
| VPC connectivity | VPC Peering connection |
| Subnets | 2 public + 2 private per VPC (8 total) |
| Internet connectivity | Internet Gateway per VPC |
| Routing | 1 shared public + 2 private route tables per VPC |
| Compute | 2 EC2 instances (t3.micro, Amazon Linux 2023 x86_64) |
| Instance access | AWS Systems Manager Session Manager |
| Security groups | SSM access and ICMP for connectivity testing |
| IAM | Instance role with SSM permissions |
| Storage | Private Amazon S3 bucket |
| Encryption | SSE-S3 (AES-256) |
| State management | Local Terraform state |

**Historical deployment results:**

- Infrastructure successfully deployed with all planned resources.
- 0 resources changed after route resource reconciliation.
- Final Terraform plan reported no changes.
- Infrastructure was subsequently destroyed to minimize costs.
- Supporting validation evidence is preserved below.

## Key Features

### 1. Multi-VPC Networking with Peering

The infrastructure provisions two VPCs connected via VPC Peering:

**VPC A (10.10.0.0/16):**
- Two Availability Zones, selected automatically from the first two available AZs in the region.
- Two public subnets, one per Availability Zone.
- Two private subnets, one per Availability Zone.
- One Internet Gateway.
- One shared public route table with peering routes.
- Two independent private route tables with peering routes.

**VPC B (10.20.0.0/16):**
- Two Availability Zones.
- Two public subnets, one per Availability Zone.
- Two private subnets, one per Availability Zone.
- One Internet Gateway.
- One shared public route table with peering routes.
- Two independent private route tables with peering routes.

**VPC Peering:**
- Active peering connection between VPC A and VPC B.
- Bidirectional routing configured in all route tables.
- Cross-VPC connectivity verified with ICMP ping tests.

**Subnet distribution:**

| VPC | Availability Zone | Subnet | CIDR |
|---|---|---|---|
| VPC A | `us-east-1a` | Public 1 | `10.10.0.0/24` |
| VPC A | `us-east-1a` | Private 1 | `10.10.1.0/24` |
| VPC A | `us-east-1b` | Public 2 | `10.10.2.0/24` |
| VPC A | `us-east-1b` | Private 2 | `10.10.3.0/24` |
| VPC B | `us-east-1a` | Public 1 | `10.20.0.0/24` |
| VPC B | `us-east-1a` | Private 1 | `10.20.1.0/24` |
| VPC B | `us-east-1b` | Public 2 | `10.20.2.0/24` |
| VPC B | `us-east-1b` | Private 2 | `10.20.3.0/24` |

Public subnets share a default route (`0.0.0.0/0`) to the Internet Gateway and routes to the peer VPC CIDR.

Each private subnet has its own route table containing the VPC local route and routes to the peer VPC CIDR. No NAT Gateway is configured.

### 2. EC2 Instances with Systems Manager Access

Two Amazon Linux 2023 x86_64 EC2 instances (t3.micro) are deployed, one in each VPC's public subnet:

- **Instance placement:** Public subnets with public IPv4 addresses for cost-optimized SSM access via the internet.
- **Remote access:** AWS Systems Manager Session Manager, avoiding SSH keys and security group SSH rules.
- **IAM permissions:** Instance role with `AmazonSSMManagedInstanceCore` policy for SSM connectivity.
- **Security groups:** Allow outbound HTTPS (443) for SSM and ICMP for connectivity testing.
- **Connectivity verification:** Bidirectional ping tests between VPC A and VPC B instances confirmed working VPC Peering.

This design avoids VPC endpoint and NAT Gateway costs while maintaining secure remote access.

### 3. Secure S3 Storage

The reusable S3 module provisions a private application bucket with:

- S3 Block Public Access enabled (all four settings).
- Server-side encryption using AES-256.
- Bucket versioning enabled.
- Bucket-owner-enforced object ownership (`BucketOwnerEnforced`).
- ACLs disabled.
- A bucket policy denying requests that do not use secure transport (TLS).

The bucket name is generated automatically using the company code, project name, environment and AWS account ID.

### 4. Centralized Company Configuration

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

The infrastructure was successfully deployed and validated using Terraform CLI, AWS CLI and the AWS Management Console. After validation, resources were destroyed to minimize costs.

The following evidence from the successful deployment is preserved:

| Evidence | Description |
|---|---|
| [VPC A Details](docs/screenshots/01-vpc-a-details.png) | VPC A configuration and CIDR block |
| [VPC Inventory](docs/screenshots/02-vpc-inventory.webp) | Both VPCs listed in the console |
| [VPC B Details](docs/screenshots/03-vpc-b-details.png) | VPC B configuration and CIDR block |
| [Subnets Inventory](docs/screenshots/04-subnets-inventory.webp) | All 8 subnets across both VPCs |
| [VPC Peering Active](docs/screenshots/05-vpc-peering-active.png) | Active peering connection status |
| [Route Tables Inventory](docs/screenshots/06-route-tables-inventory.webp) | Route table summary for both VPCs |
| [VPC A Public Routes](docs/screenshots/07-vpc-a-public-routes.png) | Internet Gateway and peering routes |
| [VPC B Public Routes](docs/screenshots/08-vpc-b-public-routes.png) | Internet Gateway and peering routes |
| [VPC A to VPC B Connectivity](docs/screenshots/09-connectivity-vpc-a-to-vpc-b.webp) | Ping test: 4 packets transmitted, 4 received, 0% loss |
| [VPC B to VPC A Connectivity](docs/screenshots/10-connectivity-vpc-b-to-vpc-a.webp) | Ping test: 4 packets transmitted, 4 received, 0% loss |

**Full validation report:** [Infrastructure Validation and Evidence](docs/validation.md)

Additional technical documentation:

- [Architecture and Design Decisions](docs/architecture.md)
- [Terraform State Management](docs/state-management.md)

## Engineering Decisions

The project demonstrates several infrastructure design decisions:

**Multi-VPC architecture with VPC Peering**

Two VPCs provide network isolation while VPC Peering enables bidirectional connectivity without internet transit. VPC Peering was chosen over Transit Gateway for cost optimization (VPC Peering has no hourly charge).

**Multi-AZ network layout**

Both VPCs span two Availability Zones, providing separate subnet placement and independent private routing tables in each AZ.

**Shared public routing**

Both public subnets in each VPC use one shared route table, avoiding unnecessary route table duplication.

**Independent private routing**

Each private subnet has its own route table, allowing future per-AZ routing and NAT configurations.

**Cost-optimized SSM access**

EC2 instances are placed in public subnets with public IPv4 addresses, allowing Systems Manager access via the internet. This avoids the recurring costs of VPC interface endpoints and NAT Gateways.

**Security-first S3 configuration**

The application bucket uses public access blocking, encryption, versioning, enforced ownership and TLS-only access.

**Reusable Terraform modules**

Networking, security groups, IAM roles, and S3 are separate modules, while company configuration, naming and common tags are managed centrally.

## Project Structure

```text
projects/01-multi-vpc-networking/
│
├── docs/
│   ├── README.md
│   ├── architecture.md
│   ├── state-management.md
│   ├── validation.md
│   └── screenshots/
│       ├── 01-vpc-a-details.png
│       ├── 02-vpc-inventory.webp
│       ├── 03-vpc-b-details.png
│       ├── 04-subnets-inventory.webp
│       ├── 05-vpc-peering-active.png
│       ├── 06-route-tables-inventory.webp
│       ├── 07-vpc-a-public-routes.png
│       ├── 08-vpc-b-public-routes.png
│       ├── 09-connectivity-vpc-a-to-vpc-b.webp
│       └── 10-connectivity-vpc-b-to-vpc-a.webp
│
├── .terraform.lock.hcl
├── ec2-instances.tf
├── iam.tf
├── locals.tf
├── main.tf
├── network.tf
├── network-vpc-b.tf
├── outputs.tf
├── providers.tf
├── security-groups.tf
├── terraform.tfvars.example
├── variables.tf
├── versions.tf
└── vpc-peering.tf

# Shared modules at repository root:
../../modules/
├── iam-instance-role/
├── networking/
├── s3/
└── security-groups/
```

## Prerequisites

- Terraform CLI 1.8 or later.
- AWS CLI configured with an approved credential method.
- An AWS identity with permissions to inspect the account and Availability Zones and create the VPC, networking resources and S3 bucket.

Never store AWS credentials, access keys, private keys or secrets in Terraform files or GitHub.

## Getting Started

### 1. Navigate to the project directory

```bash
cd projects/01-multi-vpc-networking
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

The S3 application bucket (when deployed) is **not** configured as the Terraform backend.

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

The infrastructure was deployed and tested, then destroyed to minimize costs.

When deployed, the main cost components are:

- EC2 instances (t3.micro)
- Public IPv4 addresses
- VPC Peering data transfer (in-region)
- S3 storage, requests, and data transfer

VPCs, subnets, route tables, Internet Gateways, and VPC Peering connections have no hourly charges.

The cost-optimized design avoids:
- VPC interface endpoints
- NAT Gateway
- Transit Gateway

Actual costs depend on deployment duration and usage. Review AWS pricing, account budgets and available credits before deployment.

## Scope and Future Improvements

The current implementation demonstrates:
- Multi-VPC networking with VPC Peering
- EC2 instances with AWS Systems Manager Session Manager access
- Cross-VPC connectivity testing
- Cost-optimized infrastructure design

The following capabilities are outside the current implementation:

- Container workloads (ECS, EKS)
- Load balancers and auto-scaling
- NAT Gateway support
- VPC endpoints
- Transit Gateway connectivity
- Application-level workloads and databases
- Remote Terraform state and state locking
- Separate and isolated state management for multiple environments
- GitHub Actions deployment using OIDC
- Monitoring, alarms and operational automation
- Cross-AZ application failover testing

These features can be introduced as separate, reusable modules in future project iterations.

## Clean Up

Review the infrastructure, Terraform state and destruction plan before removing resources.

The S3 module intentionally uses `force_destroy = false`. Empty the application bucket before destroying the infrastructure if it contains objects.

```bash
terraform destroy
```

Review the destruction plan and expected consequences before confirming.

---

**Project status:** Validated AWS multi-VPC infrastructure with VPC Peering, EC2 instances, and Systems Manager access. Infrastructure was successfully deployed, tested with bidirectional connectivity verification, then destroyed to minimize costs. The working Terraform modules and validation evidence are preserved in this repository.
