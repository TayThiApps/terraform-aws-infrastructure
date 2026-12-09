# Architecture

## Current baseline

The project deploys a reusable AWS network foundation across two Availability Zones, together with a secure private S3 application bucket.

```mermaid
flowchart TB
    Internet((Internet))

    subgraph AWS["AWS Account / us-east-1"]
      subgraph VPC["VPC 10.10.0.0/16"]
        IGW["Internet Gateway"]

        PublicRT["Shared public route table<br/>0.0.0.0/0 → IGW"]

        subgraph AZ1["Availability Zone 1"]
          PublicA["Public subnet<br/>10.10.0.0/24"]
          PrivateA["Private subnet<br/>10.10.1.0/24"]
          PrivateRTA["Private route table A<br/>Local route only"]
        end

        subgraph AZ2["Availability Zone 2"]
          PublicB["Public subnet<br/>10.10.2.0/24"]
          PrivateB["Private subnet<br/>10.10.3.0/24"]
          PrivateRTB["Private route table B<br/>Local route only"]
        end

        IGW --- PublicRT
        PublicRT --- PublicA
        PublicRT --- PublicB

        PrivateRTA --- PrivateA
        PrivateRTB --- PrivateB
      end

      S3["Private S3 application bucket<br/>Versioning + AES-256 encryption<br/>Public access blocked + TLS policy"]
    end

    Internet --- IGW
```

## Network components

### VPC

- CIDR block: `10.10.0.0/16`.
- DNS support enabled.
- DNS hostnames enabled.
- One VPC per invocation of the reusable networking module.

### Availability Zones and subnets

The root configuration retrieves the available Availability Zones in the selected AWS region and selects the first two.

Each Availability Zone contains:

| Availability Zone | Subnet type | CIDR |
|---|---|---|
| AZ 1 | Public | `10.10.0.0/24` |
| AZ 1 | Private | `10.10.1.0/24` |
| AZ 2 | Public | `10.10.2.0/24` |
| AZ 2 | Private | `10.10.3.0/24` |

Public subnets enable automatic public IPv4 address assignment for compatible workloads.

Private subnets do not automatically assign public IPv4 addresses.

### Internet Gateway and routing

The VPC has one Internet Gateway.

The public subnets share one route table containing:

- The VPC local route.
- A default IPv4 route (`0.0.0.0/0`) pointing to the Internet Gateway.

Each private subnet has its own route table.

The private route tables contain the VPC local route but no default route to an Internet Gateway or NAT Gateway.

This design keeps the private subnets isolated from default internet egress while allowing communication within the VPC.

A public IP address and suitable security-group and network ACL rules are still required for workloads to receive inbound internet traffic.

## S3 application bucket

The S3 module creates a private application bucket with:

- S3 Block Public Access enabled.
- Bucket-owner-enforced object ownership.
- Versioning enabled.
- AES-256 server-side encryption.
- A bucket policy requiring secure transport (TLS).

The bucket name is generated automatically using:

- Company code.
- Project name.
- Environment.
- AWS account ID.

The account ID suffix helps reduce the risk of global bucket-name collisions.

## Centralized company configuration

Company, project and environment information is managed through the root Terraform variables and local configuration.

The common resource name prefix is generated using:

`company_code-project_name-environment`

Common tags are also generated centrally and passed to the networking and S3 modules.

This allows the same infrastructure modules to be reused with different organization configurations without modifying their internal resource definitions.

## Current limitations

- No EC2 instances or container workloads are deployed.
- No workload-specific security groups are created.
- No NAT Gateway is deployed.
- Private workloads have no default internet egress.
- No VPC endpoints are configured.
- Terraform state is stored locally.
- The current implementation is a portfolio and learning project, not a production-ready platform.

Compute access will be designed separately, with AWS Systems Manager Session Manager preferred over exposing SSH access.

## Cost considerations

The current architecture avoids NAT Gateway hourly charges and compute costs because no EC2 instances or containers are included.

VPCs, subnets, route tables and Internet Gateways do not carry a direct hourly resource charge.

The S3 bucket can incur storage, request and data-transfer charges. Additional costs may arise when future workloads, public IPv4 addresses, NAT Gateways or other paid services are introduced.

Review AWS pricing and available credits before deployment.

## Next architecture increments

1. Add workload-specific security groups and a compute workload with least-privilege access.
2. Configure AWS Systems Manager Session Manager and the required IAM permissions.
3. Add VPC endpoints where they provide a useful alternative to internet egress.
4. Introduce optional NAT Gateway support with explicit cost controls.
5. Add VPC Peering and Transit Gateway connectivity as separate connectivity components.
6. Implement remote Terraform state and state locking through a separate bootstrap process.
7. Consider environment separation and GitHub Actions deployment using OIDC.

Future capabilities should be introduced as separate, reusable modules where appropriate.