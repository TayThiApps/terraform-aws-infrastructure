# Terraform state management

## Current status

The project currently uses Terraform's default **local state**. The S3 bucket created by `module.application_bucket` is an application bucket; it is not the Terraform state backend.

The original practice contained a commented-out S3 backend block. A commented block does not configure remote state. For that reason, the original backend configuration has not been copied into this repository.

## Why this matters

Terraform state can contain sensitive resource attributes. It must not be committed to Git, shared casually, or placed in an unprotected bucket.

## Planned remote-state design

Before enabling remote state, create a dedicated backend bucket in a separate bootstrap step. The target design should include:

- S3 bucket versioning.
- Server-side encryption.
- S3 public access blocked.
- A restrictive bucket policy and IAM permissions.
- S3-native state locking with `use_lockfile = true` (Terraform 1.10 or later).
- A documented state migration and recovery procedure.

Do not point the backend at the application bucket created by the same state. Backend resources need a bootstrap lifecycle so that Terraform does not depend on the state it is responsible for storing.

## Migration rule

Do not add a backend block or run `terraform init -migrate-state` until the dedicated bucket, access permissions, backup, and migration plan have been reviewed.
