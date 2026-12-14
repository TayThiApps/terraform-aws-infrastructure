# Architecture

## Project 1: Multi-VPC Architecture with VPC Peering

This project demonstrates AWS multi-VPC networking with VPC Peering, connecting two VPCs across two Availability Zones each. The infrastructure includes EC2 instances with Systems Manager access and secure S3 storage.

```mermaid
flowchart TB
    Internet((Internet))

    subgraph AWS["AWS Account / us-east-1"]
      subgraph VPCA["VPC A - 10.10.0.0/16"]
        IGWA["Internet Gateway A"]
        PublicRTA["Public route table A<br/>0.0.0.0/0 → IGW A<br/>10.20.0.0/16 → Peering"]

        subgraph AZ1A["Availability Zone 1a"]
          PublicA1["Public subnet A1<br/>10.10.0.0/24"]
          InstanceA["EC2 Instance A<br/>t3.micro, AL2023"]
          PrivateA1["Private subnet A1<br/>10.10.1.0/24"]
          PrivateRTA1["Private RT A1<br/>10.20.0.0/16 → Peering"]
        end

        subgraph AZ1B["Availability Zone 1b"]
          PublicA2["Public subnet A2<br/>10.10.2.0/24"]
          PrivateA2["Private subnet A2<br/>10.10.3.0/24"]
          PrivateRTA2["Private RT A2<br/>10.20.0.0/16 → Peering"]
        end

        IGWA --- PublicRTA
        PublicRTA --- PublicA1
        PublicRTA --- PublicA2
        PublicA1 --- InstanceA

        PrivateRTA1 --- PrivateA1
        PrivateRTA2 --- PrivateA2
      end

      Peering["VPC Peering Connection<br/>(Active)"]

      subgraph VPCB["VPC B - 10.20.0.0/16"]
        IGWB["Internet Gateway B"]
        PublicRTB["Public route table B<br/>0.0.0.0/0 → IGW B<br/>10.10.0.0/16 → Peering"]

        subgraph AZ2A["Availability Zone 1a"]
          PublicB1["Public subnet B1<br/>10.20.0.0/24"]
          InstanceB["EC2 Instance B<br/>t3.micro, AL2023"]
          PrivateB1["Private subnet B1<br/>10.20.1.0/24"]
          PrivateRTB1["Private RT B1<br/>10.10.0.0/16 → Peering"]
        end

        subgraph AZ2B["Availability Zone 1b"]
          PublicB2["Public subnet B2<br/>10.20.2.0/24"]
          PrivateB2["Private subnet B2<br/>10.20.3.0/24"]
          PrivateRTB2["Private RT B2<br/>10.10.0.0/16 → Peering"]
        end

        IGWB --- PublicRTB
        PublicRTB --- PublicB1
        PublicRTB --- PublicB2
        PublicB1 --- InstanceB

        PrivateRTB1 --- PrivateB1
        PrivateRTB2 --- PrivateB2
      end

      VPCA -.-> Peering
      VPCB -.-> Peering

      S3["Private S3 application bucket<br/>Versioning + AES-256 encryption<br/>Public access blocked + TLS policy"]
    end

    Internet --- IGWA
    Internet --- IGWB
    InstanceA -.SSM.-> Internet
    InstanceB -.SSM.-> Internet
```

## Network Components

### VPCs

**VPC A:**
- CIDR block: `10.10.0.0/16`
- DNS support enabled
- DNS hostnames enabled

**VPC B:**
- CIDR block: `10.20.0.0/16`
- DNS support enabled
- DNS hostnames enabled

### VPC Peering

A VPC Peering connection links VPC A and VPC B, enabling bidirectional network communication:

- Peering connection status: Active
- Routing configured in all route tables (public and private) in both VPCs
- Verified connectivity: 0% packet loss in bidirectional ping tests

VPC Peering was chosen over Transit Gateway for cost optimization (VPC Peering has no hourly charge).

### Availability Zones and Subnets

The root configuration retrieves the available Availability Zones in `us-east-1` and selects the first two.

Each VPC contains:

| VPC | Availability Zone | Subnet type | CIDR |
|---|---|---|---|
| VPC A | `us-east-1a` | Public | `10.10.0.0/24` |
| VPC A | `us-east-1a` | Private | `10.10.1.0/24` |
| VPC A | `us-east-1b` | Public | `10.10.2.0/24` |
| VPC A | `us-east-1b` | Private | `10.10.3.0/24` |
| VPC B | `us-east-1a` | Public | `10.20.0.0/24` |
| VPC B | `us-east-1a` | Private | `10.20.1.0/24` |
| VPC B | `us-east-1b` | Public | `10.20.2.0/24` |
| VPC B | `us-east-1b` | Private | `10.20.3.0/24` |

Public subnets enable automatic public IPv4 address assignment for compatible workloads.

Private subnets do not automatically assign public IPv4 addresses.

### Internet Gateways and Routing

Each VPC has its own Internet Gateway.

**VPC A Public Route Table:**

| Destination | Target | Purpose |
|---|---|---|
| `10.10.0.0/16` | local | VPC A local traffic |
| `10.20.0.0/16` | VPC Peering | Traffic to VPC B |
| `0.0.0.0/0` | Internet Gateway A | Internet egress |

**VPC B Public Route Table:**

| Destination | Target | Purpose |
|---|---|---|
| `10.20.0.0/16` | local | VPC B local traffic |
| `10.10.0.0/16` | VPC Peering | Traffic to VPC A |
| `0.0.0.0/0` | Internet Gateway B | Internet egress |

Each private subnet in both VPCs has its own route table containing:
- The VPC local route
- A route to the peer VPC CIDR via the VPC Peering connection
- No default route to an Internet Gateway or NAT Gateway

This design keeps the private subnets isolated from default internet egress while allowing:
- Communication within the VPC
- Cross-VPC communication via VPC Peering

## EC2 Instances and Systems Manager Access

Two Amazon Linux 2023 x86_64 EC2 instances (t3.micro) are deployed:

| Instance | VPC | Subnet | Subnet Type | Private IP |
|---|---|---|---|---|
| Instance A | VPC A | Public subnet 1 | Public | 10.10.0.179 |
| Instance B | VPC B | Public subnet 1 | Public | 10.20.0.14 |

**Instance placement rationale:**

Instances are placed in public subnets with automatically assigned public IPv4 addresses. This enables cost-optimized Systems Manager access via the internet, avoiding:

- VPC interface endpoints
- NAT Gateway

**Remote access:**

AWS Systems Manager Session Manager provides secure shell access without:
- SSH keys
- SSH security group rules
- Bastion hosts
- Public SSH exposure

**IAM permissions:**

An IAM instance role with the `AmazonSSMManagedInstanceCore` managed policy is attached to both instances.

**Security groups:**

Security groups allow:
- Outbound HTTPS (443) for Systems Manager connectivity
- ICMP (ping) for connectivity testing between VPCs

**Connectivity verification:**

Bidirectional ping tests confirmed VPC Peering connectivity:
- VPC A to VPC B: 4 packets transmitted, 4 received, 0% packet loss
- VPC B to VPC A: 4 packets transmitted, 4 received, 0% packet loss

## S3 Application Bucket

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

## Centralized Company Configuration

Company, project and environment information is managed through the root Terraform variables and local configuration.

The common resource name prefix is generated using:

`company_code-project_name-environment`

Common tags are also generated centrally and passed to the networking and S3 modules.

This allows the same infrastructure modules to be reused with different organization configurations without modifying their internal resource definitions.

## Current Implementation

This implementation demonstrates:

- **Multi-VPC networking:** Two VPCs with VPC Peering for cross-VPC connectivity
- **Multi-AZ design:** Each VPC spans two Availability Zones
- **EC2 compute:** Two t3.micro instances running Amazon Linux 2023 x86_64
- **Cost-optimized SSM access:** Public subnet placement with public IPs avoids VPC endpoints and NAT Gateway costs
- **Verified connectivity:** Bidirectional ICMP connectivity tests with 0% packet loss
- **Secure storage:** Private S3 bucket with encryption, versioning, and TLS enforcement
- **Modular design:** Reusable Terraform modules for networking, security groups, IAM, and S3

## Cost Considerations

The infrastructure was deployed and tested, then destroyed to minimize costs.

**Cost-optimized choices:**
- VPC Peering instead of Transit Gateway (VPC Peering has no hourly charge)
- Public subnet EC2 placement avoids VPC interface endpoints and NAT Gateway
- t3.micro instances for minimal compute costs

**Main cost components when deployed:**
- EC2 instances (t3.micro)
- Public IPv4 addresses
- VPC Peering data transfer (in-region)
- S3 storage, requests, and data transfer

VPCs, subnets, route tables, Internet Gateways, and VPC Peering connections have no hourly charges. Actual costs depend on deployment duration and usage.

## Limitations and Scope

**Current implementation:**
- Portfolio and learning project, not a production platform
- Local Terraform state (not remote)
- ICMP connectivity testing only (no application-level traffic)
- No NAT Gateway (private subnets have no default internet egress)
- No VPC endpoints

**Outside current scope:**
- Container workloads (ECS, EKS)
- Load balancers and auto-scaling
- Application-level workloads and databases
- TCP/UDP application traffic testing
- Cross-AZ application failover testing
- Production-grade monitoring and alarms
- Remote Terraform state and state locking
- Multiple environment isolation
- GitHub Actions deployment with OIDC

## Next Architecture Increments

1. Add application-level workload deployment and TCP connectivity testing
2. Implement load balancing and auto-scaling for high availability
3. Add container orchestration (ECS or EKS)
4. Introduce optional NAT Gateway support with explicit cost controls
5. Add VPC endpoints where they provide useful alternatives to internet egress
6. Implement Transit Gateway for hub-and-spoke or multi-VPC mesh connectivity
7. Configure remote Terraform state and state locking through a separate bootstrap process
8. Add monitoring, alarms, and operational automation
9. Consider environment separation and GitHub Actions deployment using OIDC

Future capabilities should be introduced as separate, reusable modules where appropriate.