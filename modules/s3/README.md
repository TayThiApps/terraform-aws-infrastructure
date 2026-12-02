# S3 module

Reusable S3 bucket module.

The module implementation will be reviewed and hardened before use. The target baseline includes:

- Block all public access.
- Enable bucket versioning when appropriate.
- Enable server-side encryption.
- Enforce TLS-only access through bucket policy.
- Support explicit naming and tagging.

Do not use this module for Terraform state until the backend bootstrap and state migration procedure have been designed and tested.
