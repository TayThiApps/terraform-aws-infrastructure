# Infrastructure Validation and Evidence

## Overview

This document records the deployment and validation of the AWS infrastructure managed by this Terraform project.

Validation was performed against the deployed AWS resources using Terraform CLI, AWS CLI and the AWS Management Console.

- **AWS Region:** `us-east-1`
- **Terraform deployment:** Successful
- **Resources created:** 19
- **Resources changed:** 0
- **Resources destroyed:** 0

## 1. Terraform Deployment

The infrastructure was successfully deployed using Terraform.

```text
Apply complete! Resources: 19 added, 0 changed, 0 destroyed.
```

A subsequent Terraform plan confirmed that the deployed infrastructure matched the configuration:

```text
No changes. Your infrastructure matches the configuration.
```

The Terraform state contains the managed networking and S3 resources.

## 2. Network Validation

### VPC

| Property | Expected configuration | Result |
|---|---|---|
| VPC CIDR | `10.10.0.0/16` | Verified |
| DNS support | Enabled | Verified |
| DNS hostnames | Enabled | Verified |
| Availability Zones | 2 | Verified |
| Public subnets | 2 | Verified |
| Private subnets | 2 | Verified |

### Subnet distribution

| Availability Zone | Subnet | CIDR |
|---|---|---|
| `us-east-1a` | Public 1 | `10.10.0.0/24` |
| `us-east-1a` | Private 1 | `10.10.1.0/24` |
| `us-east-1b` | Public 2 | `10.10.2.0/24` |
| `us-east-1b` | Private 2 | `10.10.3.0/24` |

The AWS VPC Resource Map was inspected to verify the deployed network layout and resource associations.

![AWS VPC Resource Map](screenshots/01-vpc-resource-map.png)

## 3. Route Table Validation

Route tables and subnet associations were inspected using the AWS CLI:

```bash
aws ec2 describe-route-tables \
  --filters "Name=vpc-id,Values=YOUR_VPC_ID" \
  --region us-east-1 \
  --query 'RouteTables[].{Table:RouteTableId,Subnets:Associations[].SubnetId,Routes:Routes[].{Destination:DestinationCidrBlock,Target:GatewayId,State:State}}' \
  --output json \
  --no-cli-pager
```

### Public route table

The public route table is shared by both public subnets.

| Destination | Target | State |
|---|---|---|
| `10.10.0.0/16` | local | Active |
| `0.0.0.0/0` | Internet Gateway | Active |

Both public subnet associations were verified.

![Public route table](screenshots/02-public-route-table.png)

### Private route tables

Each private subnet has an independent route table.

Both tables contain only the VPC local route:

| Destination | Target | State |
|---|---|---|
| `10.10.0.0/16` | local | Active |

No default internet route (`0.0.0.0/0`) is configured in either private route table.

![Private route table AZ 1](screenshots/03-private-route-table-az1.png)

![Private route table AZ 2](screenshots/04-private-route-table-az2.png)

### Routing validation result

The deployed routing configuration matches the intended design:

- Both public subnets share the public route table.
- Each private subnet uses its own route table.
- Public default traffic is routed through the Internet Gateway.
- Private subnets have no default internet egress route.

AWS also creates a main route table automatically for the VPC. It contains the local VPC route and is not one of the three custom route tables managed by this module.

## 4. S3 Security Validation

The application bucket was inspected using AWS CLI commands and the AWS Management Console.

### 4.1 Block Public Access

All four S3 Block Public Access settings were confirmed as enabled:

- `BlockPublicAcls`
- `IgnorePublicAcls`
- `BlockPublicPolicy`
- `RestrictPublicBuckets`

![S3 Block Public Access](screenshots/06-s3-block-public-access.png)

### 4.2 Server-side encryption

Default bucket encryption was verified as:

| Property | Result |
|---|---|
| Encryption type | SSE-S3 |
| Algorithm | AES-256 |
| Bucket Key | Disabled |
| SSE-C | Blocked |

![S3 default encryption](screenshots/08-s3-default-encryption.png)

### 4.3 Bucket versioning

Bucket versioning was confirmed as enabled.

![S3 versioning](screenshots/07-s3-versioning.png)

### 4.4 Object ownership

Object ownership was confirmed as `BucketOwnerEnforced`.

ACLs are disabled, and bucket and object access is managed through policies.

![S3 object ownership](screenshots/09-s3-object-ownership.png)

### 4.5 TLS enforcement

The bucket policy was inspected using:

```bash
aws s3api get-bucket-policy \
  --bucket YOUR_BUCKET_NAME \
  --region us-east-1 \
  --query Policy \
  --output text \
  --no-cli-pager
```

The policy contains an explicit `Deny` statement for requests where:

```json
{
  "Bool": {
    "aws:SecureTransport": "false"
  }
}
```

This enforces secure transport for S3 requests.

![S3 TLS bucket policy](screenshots/05-s3-tls-bucket-policy.png)

## 5. Validation Summary

| Validation | Result |
|---|---|
| Terraform formatting | Passed |
| Terraform validation | Passed |
| Terraform deployment | Successful |
| Post-deployment Terraform plan | No changes |
| VPC and subnet layout | Verified |
| Public route table | Verified |
| Private route tables | Verified |
| S3 public access block | 4/4 enabled |
| S3 default encryption | AES-256 verified |
| S3 versioning | Enabled |
| S3 object ownership | BucketOwnerEnforced |
| S3 TLS policy | Deny insecure transport verified |

## 6. Scope and Limitations

This validation confirms the deployed infrastructure configuration and resource associations.

The following capabilities were not tested or deployed as part of this iteration:

- EC2 or container workloads.
- End-to-end application connectivity.
- Actual inbound or outbound traffic tests.
- NAT Gateway connectivity.
- VPC endpoints.
- Cross-AZ workload failover.
- Application-level availability or disaster recovery.
- Remote Terraform state.

The two-AZ layout provides network segmentation across Availability Zones, but it does not by itself demonstrate application high availability.

## 7. Cost Considerations

The current implementation does not deploy EC2 instances or NAT Gateways.

The S3 bucket may incur storage, request and data-transfer charges.

Additional services should only be introduced after reviewing AWS pricing, available credits and the project's budget constraints.

---

**Validation status:** The deployed baseline matches the intended Terraform configuration and its principal networking and S3 security settings were verified against AWS.
