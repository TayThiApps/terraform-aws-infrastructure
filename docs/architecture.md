# Architecture

## Current baseline

```mermaid
flowchart TB
    Internet((Internet))
    subgraph AWS["AWS account / us-east-1"]
      subgraph VPC["VPC 10.10.0.0/16"]
        IGW["Internet Gateway"]
        PublicRT["Public route table<br/>0.0.0.0/0 → IGW"]
        PublicSubnet["Public subnet<br/>10.10.0.0/24"]
        PrivateRT["Private route table<br/>local route only"]
        PrivateSubnet["Private subnet<br/>10.10.1.0/24"]
        IGW --- PublicRT
        PublicRT --- PublicSubnet
        PrivateRT --- PrivateSubnet
      end
      S3["Private S3 application bucket<br/>Versioning + encryption + TLS policy"]
    end
    Internet --- IGW
```

## Network behavior

- The VPC enables DNS support and DNS hostnames.
- Resources in the public subnet can receive public IPv4 addresses on launch and use the Internet Gateway route. A public IP and suitable security-group rules are still required for inbound access.
- The private subnet is associated with a separate route table containing no internet route. It can communicate within the VPC, but it does not have internet egress.
- No NAT Gateway is deployed in this baseline. This avoids adding hourly and data-processing costs before a workload requires outbound internet access.
- No EC2 instances or security groups are created yet. Compute access will be designed separately, with Systems Manager preferred over exposing SSH.

## S3 baseline

The S3 module creates a bucket with public access blocked, bucket ownership enforced, versioning enabled, AES-256 server-side encryption, and a bucket policy that denies non-TLS requests.

## Next architecture increments

1. Add workload security groups and an EC2 or container workload with least-privilege access.
2. Add SSM access and the minimum IAM permissions required.
3. Add a remote Terraform backend through a separate bootstrap process.
4. Add reusable VPC and environment modules after the baseline is understood and tested.
