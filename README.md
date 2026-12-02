# Terraform AWS Infrastructure

A modular, Infrastructure as Code project for provisioning AWS infrastructure with Terraform.

> **Project status:** Initial structure. The first implementation is being adapted from a learning exercise and will be hardened before any production use.

## Goals

- Provision a clearly structured AWS network.
- Use reusable Terraform modules.
- Keep environment-specific configuration outside version control.
- Store Terraform state remotely in a secured S3 backend.
- Introduce validation and automated checks through GitHub Actions.
- Document design decisions and operational procedures.

## Planned architecture

The initial implementation focuses on a VPC foundation in **US East (N. Virginia)**, with public and private subnet tiers. Subsequent iterations will add routing, compute, security, and remote state in deliberate steps.

## Repository layout

```text
.
├── modules/
│   └── s3/
├── scripts/
├── docs/
├── .github/
│   └── workflows/
├── .gitignore
├── README.md
└── terraform.tfvars.example
```

The layout will evolve as the infrastructure is refactored into reusable modules and separate environments.

## Prerequisites

- Terraform CLI (version constraint will be defined in the root configuration).
- An AWS account and an identity with only the permissions required for the deployment.
- AWS CLI configured with a named profile or another supported credential mechanism.

## Getting started

1. Clone this repository.
2. Review the Terraform configuration and the example variables.
3. Configure AWS credentials outside the repository.
4. Initialize Terraform, review the plan, and apply only after checking the resources and costs.

```bash
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan
```

Do not run `terraform apply` until the configuration, network exposure, and estimated costs have been reviewed.

## Security

- Never commit AWS credentials, private keys, Terraform state, or real `.tfvars` files.
- The example variable file contains placeholders only.
- Restrict administrative ingress. SSH should not be exposed to the entire internet.
- Treat Terraform state as sensitive: it can contain resource attributes and secrets.
- Remote state, encryption, versioning, and state locking will be configured and verified before this project is used collaboratively.

## Cost and cleanup

AWS resources can incur charges even when idle. Review the plan before deployment and destroy test resources when they are no longer needed:

```bash
terraform destroy
```

## Learning and implementation notes

This is an evolving portfolio project. Design decisions, validation, and deployment workflows will be documented as they are implemented and tested.
