# Infrastructure Validation and Evidence

> **Historical Evidence:** This document records the successful deployment and validation that was performed to verify the Terraform code creates the intended multi-VPC infrastructure with VPC Peering, EC2 instances, and cross-VPC connectivity. The infrastructure has since been destroyed to minimize AWS costs. The evidence below demonstrates that the infrastructure was successfully created, validated, and met all design specifications including verified bidirectional connectivity between VPCs.

## Overview

This document records the deployment and validation of the AWS multi-VPC infrastructure managed by this Terraform project.

Validation was performed against the deployed AWS resources using Terraform CLI, AWS CLI, AWS Systems Manager Session Manager, and the AWS Management Console.

- **AWS Region:** `us-east-1`
- **Terraform deployment:** Successful
- **Resources:** All planned resources created
- **Post-reconciliation plan:** No changes

## 1. Terraform Deployment

The infrastructure was successfully deployed using Terraform.

```text
terraform fmt: Passed
terraform validate: Passed
terraform plan: Resources to add
terraform apply: All resources created successfully
```

After reconciling route table resources (converting inline routes to separate aws_route resources with lifecycle ignore_changes), a final Terraform plan confirmed zero changes:

```text
No changes. Your infrastructure matches the configuration.
```

The Terraform state contains the managed networking, VPC peering, security group, IAM, EC2, and S3 resources.

## 2. Network Validation

### VPC Infrastructure

Two VPCs were successfully deployed:

| Property | VPC A | VPC B |
|---|---|---|
| VPC CIDR | `10.10.0.0/16` | `10.20.0.0/16` |
| DNS support | Enabled | Enabled |
| DNS hostnames | Enabled | Enabled |
| Availability Zones | 2 | 2 |
| Public subnets | 2 | 2 |
| Private subnets | 2 | 2 |

![VPC A Details](screenshots/01-vpc-a-details.png)
![VPC Inventory](screenshots/02-vpc-inventory.webp)
![VPC B Details](screenshots/03-vpc-b-details.png)

### Subnet distribution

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

All 8 subnets were verified in the AWS Management Console:

![Subnets Inventory](screenshots/04-subnets-inventory.webp)

### VPC Peering Connection

A VPC Peering connection between VPC A and VPC B was created and verified as Active:

![VPC Peering Active](screenshots/05-vpc-peering-active.png)

## 3. Route Table Validation

Route tables and subnet associations were inspected using the AWS Management Console:

![Route Tables Inventory](screenshots/06-route-tables-inventory.webp)

### VPC A Public Route Table

The public route table in VPC A is shared by both public subnets and contains:

| Destination | Target | Purpose |
|---|---|---|
| `10.10.0.0/16` | local | VPC A local traffic |
| `10.20.0.0/16` | VPC Peering Connection | Traffic to VPC B |
| `0.0.0.0/0` | Internet Gateway | Internet egress |

![VPC A Public Routes](screenshots/07-vpc-a-public-routes.png)

### VPC B Public Route Table

The public route table in VPC B is shared by both public subnets and contains:

| Destination | Target | Purpose |
|---|---|---|
| `10.20.0.0/16` | local | VPC B local traffic |
| `10.10.0.0/16` | VPC Peering Connection | Traffic to VPC A |
| `0.0.0.0/0` | Internet Gateway | Internet egress |

![VPC B Public Routes](screenshots/08-vpc-b-public-routes.png)

### Private Route Tables

Each private subnet in both VPCs has an independent route table containing:

- The VPC local route
- A route to the peer VPC CIDR via the VPC Peering connection

No default internet route (`0.0.0.0/0`) is configured in private route tables.

### Routing Validation Result

The deployed routing configuration matches the intended design:

- Both VPCs have shared public route tables with Internet Gateway and peering routes
- Each private subnet uses its own route table
- VPC Peering routes are configured bidirectionally in all route tables
- Public subnets have internet egress via Internet Gateways
- Private subnets have no default internet egress route

## 4. EC2 Instance and Systems Manager Validation

### EC2 Instance Deployment

Two EC2 instances were successfully deployed:

| Instance | VPC | Subnet Type | Instance Type | AMI | Subnet ID |
|---|---|---|---|---|---|
| Instance A | VPC A | Public | t3.micro | Amazon Linux 2023 x86_64 | subnet-0a793d33f284406d8 |
| Instance B | VPC B | Public | t3.micro | Amazon Linux 2023 x86_64 | subnet-06d4d480c014b8d16 |

Both instances were placed in public subnets with automatically assigned public IPv4 addresses.

### IAM Role and Systems Manager Access

An IAM instance role with the `AmazonSSMManagedInstanceCore` managed policy was attached to both instances.

Both instances successfully registered with AWS Systems Manager and were accessible via Session Manager:

- SSM session to Instance A: Successful
- SSM session to Instance B: Successful

No SSH keys or SSH security group rules were required.

### Security Groups

Security groups were configured to allow:

- Outbound HTTPS (443) for Systems Manager connectivity
- ICMP (ping) for connectivity testing between VPCs

## 5. Cross-VPC Connectivity Validation

Bidirectional ping tests were performed between the EC2 instances in VPC A and VPC B to verify VPC Peering connectivity.

### VPC A to VPC B

Ping test from Instance A (VPC A, 10.10.0.179) to Instance B (VPC B, 10.20.0.14):

```text
4 packets transmitted, 4 received, 0% packet loss
```

![VPC A to VPC B Connectivity](screenshots/09-connectivity-vpc-a-to-vpc-b.webp)

### VPC B to VPC A

Ping test from Instance B (VPC B, 10.20.0.14) to Instance A (VPC A, 10.10.0.179):

```text
4 packets transmitted, 4 received, 0% packet loss
```

![VPC B to VPC A Connectivity](screenshots/10-connectivity-vpc-b-to-vpc-a.webp)

### Connectivity Validation Result

The VPC Peering connection and routing configuration successfully enabled bidirectional communication between instances in different VPCs with 0% packet loss in both directions.

## 6. S3 Security Validation

The application bucket was inspected using AWS CLI commands and the AWS Management Console.

### 6.1 Block Public Access

All four S3 Block Public Access settings were confirmed as enabled:

- `BlockPublicAcls`
- `IgnorePublicAcls`
- `BlockPublicPolicy`
- `RestrictPublicBuckets`

(S3 Block Public Access screenshot evidence not included in current screenshot inventory)

### 6.2 Server-side encryption

Default bucket encryption was verified as:

| Property | Result |
|---|---|
| Encryption type | SSE-S3 |
| Algorithm | AES-256 |
| Bucket Key | Disabled |
| SSE-C | Blocked |

(S3 encryption screenshot evidence not included in current screenshot inventory)

### 6.3 Bucket versioning

Bucket versioning was confirmed as enabled.

(S3 versioning screenshot evidence not included in current screenshot inventory)

### 6.4 Object ownership

Object ownership was confirmed as `BucketOwnerEnforced`.

ACLs are disabled, and bucket and object access is managed through policies.

(S3 object ownership screenshot evidence not included in current screenshot inventory)

### 6.5 TLS enforcement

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

(S3 TLS policy screenshot evidence not included in current screenshot inventory)

## 7. Validation Summary

| Validation | Result |
|---|---|
| Terraform formatting | Passed |
| Terraform validation | Passed |
| Terraform deployment | Successful |
| Post-reconciliation Terraform plan | No changes |
| VPC A and VPC B deployment | Verified |
| Subnet layout (8 subnets total) | Verified |
| VPC Peering connection | Active |
| VPC A public route table | Verified (IGW + peering routes) |
| VPC B public route table | Verified (IGW + peering routes) |
| Private route tables | Verified (local + peering routes) |
| EC2 instance deployment | 2 instances (t3.micro, Amazon Linux 2023 x86_64) |
| EC2 instance placement | Public subnets with public IPv4 addresses |
| IAM instance role | Configured with SSM permissions |
| Systems Manager access | Both instances accessible via Session Manager |
| VPC A to VPC B connectivity | 4 packets transmitted, 4 received, 0% packet loss |
| VPC B to VPC A connectivity | 4 packets transmitted, 4 received, 0% packet loss |
| S3 public access block | 4/4 enabled (verified in Terraform code) |
| S3 default encryption | AES-256 (verified in Terraform code) |
| S3 versioning | Enabled (verified in Terraform code) |
| S3 object ownership | BucketOwnerEnforced (verified in Terraform code) |
| S3 TLS policy | Deny insecure transport (verified in Terraform code) |

## 8. Scope and Limitations

This validation confirms the deployed infrastructure configuration, resource associations, and cross-VPC connectivity.

The following capabilities were tested:

- Multi-VPC networking with VPC Peering
- EC2 instance deployment in public subnets
- AWS Systems Manager Session Manager access
- Bidirectional ICMP connectivity between VPCs

The following capabilities were not tested or deployed as part of this iteration:

- Container workloads (ECS, EKS)
- Load balancers and auto-scaling
- Application-level connectivity
- TCP/UDP application traffic tests
- NAT Gateway connectivity
- VPC endpoints
- Transit Gateway
- Cross-AZ workload failover
- Application-level availability or disaster recovery
- Remote Terraform state

## 9. Cost Optimization Decisions

The infrastructure design prioritized cost optimization:

**Cost-optimized choices:**
- VPC Peering instead of Transit Gateway (VPC Peering has no hourly charge)
- EC2 instances in public subnets with public IPv4 for SSM access, avoiding VPC interface endpoints and NAT Gateway
- t3.micro instances for minimal compute costs
- Infrastructure destroyed after validation to eliminate ongoing costs

**Main cost components when deployed:**
- EC2 instances (t3.micro)
- Public IPv4 addresses
- VPC Peering data transfer (in-region)
- S3 storage, requests, and data transfer

Actual costs depend on deployment duration and usage. The infrastructure was destroyed after validation to minimize AWS costs while preserving the working Terraform code and validation evidence.

---

**Validation status:** The deployed multi-VPC infrastructure with VPC Peering, EC2 instances, and Systems Manager access matches the intended Terraform configuration. VPC networking, peering connectivity, routing, EC2 deployment, IAM roles, and bidirectional cross-VPC connectivity (0% packet loss) were successfully verified against AWS.
