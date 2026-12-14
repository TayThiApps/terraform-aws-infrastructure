# Terraform AWS Infrastructure

A modular Infrastructure as Code project for building secure AWS multi-VPC architectures using Terraform.

The project is designed as a reusable infrastructure template. Company details, project settings, resource naming and common tags are managed centrally through Terraform variables and locals.

**Current scope:** Two VPCs connected via VPC Peering, deployed across two Availability Zones each, eight subnets, Internet Gateways, route tables with peering routes, EC2 instances with Systems Manager access, security groups, IAM roles, and a secure private S3 application bucket.

This is a portfolio and learning project, not a production-ready platform.

## Architecture

### Multi-VPC Networking with VPC Peering

**VPC A (`10.10.0.0/16`):**
- Two Availability Zones, selected automatically from the first two available AZs in the configured AWS region.
- Two public subnets, one per AZ.
- Two private subnets, one per AZ.
- One Internet Gateway attached to the VPC.
- One shared public route table with a default route to the Internet Gateway and routes to VPC B.
- Two private route tables, one per AZ, with routes to VPC B.

**VPC B (`10.20.0.0/16`):**
- Two Availability Zones.
- Two public subnets, one per AZ.
- Two private subnets, one per AZ.
- One Internet Gateway attached to the VPC.
- One shared public route table with a default route to the Internet Gateway and routes to VPC A.
- Two private route tables, one per AZ, with routes to VPC A.

**VPC Peering:**
- Active VPC Peering connection between VPC A and VPC B.
- Bidirectional routing configured in all route tables.
- Cross-VPC connectivity verified with ICMP ping tests (0% packet loss).

Private subnets have no NAT Gateway or default internet route.

### EC2 Instances with Systems Manager Access

Two Amazon Linux 2023 x86_64 EC2 instances (t3.micro), one in each VPC's public subnet:

- **Instance placement:** Public subnets with public IPv4 addresses for cost-optimized SSM access via the internet.
- **Remote access:** AWS Systems Manager Session Manager, avoiding SSH keys and SSH security group rules.
- **IAM permissions:** Instance role with `AmazonSSMManagedInstanceCore` policy.
- **Security groups:** Allow outbound HTTPS (443) for SSM and ICMP for connectivity testing.

This design avoids the recurring costs of VPC interface endpoints and NAT Gateways.

### S3 Application Bucket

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
│   ├── state-management.md
│   └── validation.md
├── modules/
│   ├── networking/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   ├── security-groups/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   ├── iam/
│   │   ├── main.tf
│   │   ├── outputs.tf
│   │   └── variables.tf
│   └── s3/
│       ├── README.md
│       ├── main.tf
│       ├── outputs.tf
│       └── variables.tf
├── .gitignore
├── ec2-instances.tf
├── locals.tf
├── main.tf
├── network.tf
├── network-vpc-b.tf
├── outputs.tf
├── providers.tf
├── terraform.tfvars.example
├── variables.tf
├── versions.tf
└── vpc-peering.tf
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

- VPC A ID, subnet IDs, and route table IDs.
- VPC B ID, subnet IDs, and route table IDs.
- VPC Peering connection ID.
- EC2 instance IDs and private IP addresses.
- Security group IDs.
- IAM instance role ARN.
- Application S3 bucket name and ARN.

These outputs allow other infrastructure components to consume the resources created by the modules.

## Important Network Behavior

Public subnets have a default route to the Internet Gateway and routes to the peer VPC CIDR. They automatically assign public IPv4 addresses to compatible instances launched in them.

A route to an Internet Gateway does not automatically make a workload publicly accessible. Public IP addressing and security-group or network ACL rules must also permit the intended traffic.

Private subnets have their own route tables with routes to the peer VPC CIDR but no default route to the public internet.

No NAT Gateway is created. Workloads in private subnets therefore do not have default internet egress.

VPC Peering enables bidirectional communication between instances in different VPCs.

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

## Cost Considerations

The infrastructure was deployed and tested, then destroyed to minimize costs.

When deployed, the main cost components are:

- EC2 instances (t3.micro)
- Public IPv4 addresses
- VPC Peering data transfer (in-region)
- S3 storage, requests, and data transfer

The cost-optimized design avoids:
- VPC interface endpoints
- NAT Gateway
- Transit Gateway

Actual costs depend on deployment duration and usage. Review AWS pricing and your available credits before deployment.

## Deferred Work

The following capabilities are outside the current project scope:

- Container workloads (ECS, EKS)
- Load balancers and auto-scaling
- NAT Gateway configuration
- VPC endpoints
- Transit Gateway connectivity
- Application-level workloads and databases
- Security groups for application-specific traffic
- Remote Terraform state and state locking
- Separate and isolated state management for multiple environments
- GitHub Actions deployment using OIDC
- Monitoring, alarms and operational automation

These features can be introduced as separate project iterations.

## Clean up

Review the infrastructure and state before destroying resources.

The S3 module intentionally uses `force_destroy = false`. Empty the application bucket before destroying the infrastructure if it contains objects.

```bash
terraform destroy
```

Review the destruction plan and expected consequences before confirming.