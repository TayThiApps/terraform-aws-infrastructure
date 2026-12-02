# Terraform AWS Infrastructure

A modular Infrastructure as Code project for building a secure AWS foundation with Terraform.

**Current scope:** one VPC, a public subnet, an isolated private subnet, and a private S3 bucket module. This is the first refactored baseline, not a production-ready platform yet.

## Architecture

- VPC with DNS support enabled.
- Public subnet routed to an Internet Gateway.
- Private subnet with its own route table and **no internet route**.
- S3 bucket with public access blocked, versioning enabled, server-side encryption, bucket-owner-enforced ownership, and a policy requiring TLS.
- Common resource tags managed through Terraform.

See [docs/architecture.md](docs/architecture.md) for the network view and current limitations.

## Repository layout

```text
.
├── .github/workflows/terraform-ci.yml
├── docs/
├── modules/
│   └── s3/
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
- AWS CLI configured with a named profile, IAM Identity Center, or another approved credential method.
- An AWS identity with permissions to create the VPC, networking resources, and S3 bucket used by this project.

Do not put AWS credentials in Terraform files or GitHub.

## Deploy

1. Clone the repository.
2. Create your local variable file:

   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

3. Edit `terraform.tfvars`. In particular, choose an S3 bucket name that is globally unique.
4. Authenticate to AWS outside the repository. For example, with a configured CLI profile:

   ```bash
   aws sso login --profile YOUR_PROFILE
   export AWS_PROFILE=YOUR_PROFILE
   ```

5. Initialize, format, validate, and inspect the plan:

   ```bash
   terraform init
   terraform fmt -recursive
   terraform validate
   terraform plan
   ```

6. Apply only after reviewing the plan and expected AWS charges:

   ```bash
   terraform apply
   ```

## Important network behavior

The public subnet has a default route to the Internet Gateway. The private subnet is intentionally isolated: it has no NAT Gateway and no route to the public internet. Add NAT or VPC endpoints only when a workload requires them and the associated cost and security implications have been reviewed.

## State management

Terraform state is **local in this first iteration**. The S3 application bucket created by this project is not configured as the Terraform backend. See [docs/state-management.md](docs/state-management.md) before introducing remote state or collaborating on deployments.

Never commit `.tfstate`, `.tfstate.backup`, real `.tfvars`, private keys, or the `.terraform/` directory.

## CI checks

GitHub Actions runs Terraform formatting and validation checks for pushes and pull requests. The validation workflow does not deploy infrastructure and does not need AWS credentials.

## Deferred work

The EC2 resources from the original exercise are not included yet. They depended on a pre-existing EC2 key pair and a configurable ingress rule that had been set to allow traffic from anywhere. Compute will be added after we design a safer access path (preferably AWS Systems Manager Session Manager) and explicit security-group rules.

A remote S3 backend, state locking, multiple environments, reusable VPC modules, and deployment through GitHub Actions with OIDC are planned follow-up iterations.

## Clean up

Review the resources before destroying them. The S3 module intentionally does not force-delete bucket contents.

```bash
terraform destroy
```
