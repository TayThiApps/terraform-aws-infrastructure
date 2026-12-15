# Project 4: Private Database Infrastructure

## Overview

This project deploys a secure AWS infrastructure for RDS PostgreSQL in private subnets with EC2 access via AWS Systems Manager Session Manager. The architecture demonstrates private database connectivity without exposing any resources to the public internet.

**Architecture:** EC2 (private subnet) → Security Group → RDS PostgreSQL (isolated database subnet)

**Objectives:**
- Deploy a private PostgreSQL database inaccessible from the internet
- Provide secure EC2 access via Systems Manager Session Manager (no SSH, no public IP)
- Demonstrate security group chaining for database access control
- Validate end-to-end database connectivity from a private EC2 instance

**Status:** Successfully deployed, tested, and validated. EC2-to-RDS PostgreSQL connectivity confirmed with SQL queries. All 31 Terraform-managed resources have been destroyed after validation. Terraform configuration, README, and evidence screenshots are retained in this repository.

## Deployment Summary

| Component | Implementation |
|-----------|----------------|
| Cloud Provider | Amazon Web Services |
| AWS Region | `us-east-1` |
| Infrastructure as Code | Terraform |
| Terraform Resources | 31 |
| VPC | 10.40.0.0/16 |
| Subnets | 1 public + 1 application + 2 database |
| Internet Connectivity | NAT Gateway for EC2 outbound |
| Compute | 1 EC2 instance (t3.micro, Amazon Linux 2023) |
| Database | RDS PostgreSQL 16.13 (db.t4g.micro, Single-AZ) |
| Instance Access | AWS Systems Manager Session Manager |
| Database Access | Private connectivity via security group |
| Encryption | EC2 EBS and RDS storage encrypted |
| State Management | Local Terraform state |

## Architecture

### Simplified Overview

```mermaid
flowchart TB
    subgraph Internet
        User((User))
    end

    subgraph AWS["AWS Region: us-east-1"]
        subgraph VPC["VPC: 10.40.0.0/16"]
            subgraph Public["Public Subnet (10.40.0.0/24)"]
                IGW[Internet Gateway]
                NAT[NAT Gateway]
            end

            subgraph AppSubnet["Private Application Subnet (10.40.1.0/24)"]
                EC2[EC2 t3.micro<br/>No Public IP<br/>SSM Agent]
            end

            subgraph DBSubnets["Private Database Subnets"]
                subgraph DBA["10.40.10.0/24 (AZ-A)"]
                    RDS[(RDS PostgreSQL<br/>16.13<br/>db.t4g.micro)]
                end
                subgraph DBB["10.40.11.0/24 (AZ-B)"]
                    DBB_Note[Subnet Group<br/>Requirement]
                end
            end

            S3EP[S3 Gateway<br/>Endpoint]
        end

        SSM[Systems Manager<br/>Endpoints]
    end

    User -->|AWS CLI| SSM
    EC2 -->|HTTPS outbound<br/>SSM Agent connects| NAT
    NAT --> IGW
    IGW --> SSM
    SSM ---|Session brokered over agent-initiated channel| EC2
    EC2 -->|Port 5432| RDS
    EC2 -.->|HTTPS| S3EP
```

**SSM Session Manager Flow:** The user runs `aws ssm start-session` via AWS CLI, which communicates with the Systems Manager service. The SSM Agent on EC2 initiates and maintains outbound HTTPS connections to Systems Manager endpoints through the NAT Gateway. Session Manager brokers the interactive session over these agent-initiated channels. There is no inbound network connection to EC2.

### Detailed Architecture

```
                              ┌─────────────────────────────────────────────────────────────────────┐
                              │                         VPC 10.40.0.0/16                            │
                              │                                                                     │
┌──────────────┐              │  ┌─────────────────────────────────────────────────────────────┐   │
│   Internet   │              │  │                     Public Subnet                           │   │
│              │◄────────────►│  │                     10.40.0.0/24 (AZ-A)                     │   │
└──────────────┘              │  │                                                             │   │
       ▲                      │  │  ┌─────────────┐              ┌─────────────┐               │   │
       │                      │  │  │   Internet  │              │     NAT     │               │   │
       │                      │  │  │   Gateway   │              │   Gateway   │               │   │
       │                      │  │  └──────┬──────┘              └──────┬──────┘               │   │
       │                      │  │         │                            │                      │   │
       │                      │  └─────────┼────────────────────────────┼──────────────────────┘   │
       │                      │            │                            │                          │
       │                      │            │ Public RT                  │                          │
       │                      │            │ 0.0.0.0/0 → IGW            │                          │
       │                      │            │                            ▲                          │
       │                      │  ┌─────────┼────────────────────────────┼──────────────────────┐   │
       │                      │  │         │   Private Application Subnet                      │   │
       │                      │  │         │   10.40.1.0/24 (AZ-A)                             │   │
       │                      │  │         │                            │                      │   │
       │                      │  │         │   ┌─────────────┐          │                      │   │
       │                      │  │         │   │     EC2     │──────────┘ Private App RT       │   │
       │                      │  │         │   │  (t3.micro) │   HTTPS    0.0.0.0/0 → NAT      │   │
       │                      │  │         │   │  No public  │   outbound                      │   │
       │                      │  │         │   │     IP      │   to SSM                        │   │
       │                      │  │         │   │  SSM Agent  │─────────────────┐               │   │
       │                      │  │         │   └─────────────┘                 │               │   │
       │                      │  │         │         │                         │               │   │
       │                      │  └─────────┼─────────┼─────────────────────────┼───────────────┘   │
       │                      │            │         │ Port 5432               │                   │
       │                      │            │         ▼                         │                   │
       │                      │  ┌─────────┼───────────────────────────────────┼───────────────┐   │
       │                      │  │         │   Private Database Subnets        │               │   │
       │                      │  │         │                                   │               │   │
       │                      │  │   ┌─────┴─────────────┐    ┌────────────────┴───────────┐   │   │
       │                      │  │   │   Database A      │    │        Database B          │   │   │
       │                      │  │   │   10.40.10.0/24   │    │      10.40.11.0/24         │   │   │
       │                      │  │   │      (AZ-A)       │    │         (AZ-B)             │   │   │
       │                      │  │   │                   │    │                            │   │   │
       │                      │  │   │  ┌─────────────┐  │    │   (Subnet required for     │   │   │
       │                      │  │   │  │     RDS     │  │    │    RDS subnet group)       │   │   │
       │                      │  │   │  │ PostgreSQL  │  │    │                            │   │   │
       │                      │  │   │  │ (db.t4g.mi) │  │    │                            │   │   │
       │                      │  │   │  │  Single-AZ  │  │    │  Database RT: No default   │   │   │
       │                      │  │   │  └─────────────┘  │    │  route (isolated)          │   │   │
       │                      │  │   └───────────────────┘    └────────────────────────────┘   │   │
       │                      │  │                                                             │   │
       │                      │  └─────────────────────────────────────────────────────────────┘   │
       │                      │                                                                     │
       │                      │                       ┌─────────────────┐                          │
       │                      │                       │   S3 Gateway    │                          │
       │                      │                       │    Endpoint     │                          │
       │                      │                       └────────┬────────┘                          │
       │                      │                                │                                   │
       └──────────────────────┼────────────────────────────────┼───────────────────────────────────┘
         SSM Agent initiates  │                                │
         outbound HTTPS to    │                                ▼
         SSM endpoints        │                        ┌───────────────┐
         via NAT Gateway      │                        │      S3       │
                              │                        └───────────────┘
                              │
                              │   Session Manager brokers the session
                              │   through agent-initiated channels.
                              │   No inbound path to EC2.
```

### Traffic Flow

1. **SSM Session:** User runs `aws ssm start-session` via AWS CLI. The SSM Agent on EC2 maintains outbound HTTPS connections to Systems Manager endpoints through the NAT Gateway. Session Manager brokers the interactive session through these agent-initiated channels. There is no inbound network path from Systems Manager to EC2.
2. **Database:** EC2 connects to RDS PostgreSQL on port 5432. Security groups permit traffic from EC2 SG to RDS SG.
3. **Database Isolation:** RDS is in private subnets with no route to the internet or NAT Gateway.
4. **S3 Access:** EC2 uses the S3 Gateway Endpoint for S3 traffic, avoiding NAT Gateway data charges.

## AWS Services and Resources

### Terraform Resources Created

| Resource Type | Count | Purpose |
|---------------|-------|---------|
| `aws_vpc` | 1 | Isolated network (10.40.0.0/16) |
| `aws_subnet` | 4 | 1 public + 1 application + 2 database |
| `aws_internet_gateway` | 1 | Public internet access for NAT Gateway |
| `aws_nat_gateway` | 1 | EC2 outbound internet access |
| `aws_eip` | 1 | Elastic IP for NAT Gateway |
| `aws_route_table` | 3 | Public, application, database |
| `aws_route_table_association` | 4 | Subnet routing |
| `aws_route` | 2 | Internet and NAT routes |
| `aws_vpc_endpoint` | 1 | S3 Gateway Endpoint |
| `aws_security_group` | 2 | EC2 + RDS security groups |
| `aws_vpc_security_group_*_rule` | 4 | Ingress/egress rules |
| `aws_instance` | 1 | EC2 application instance |
| `aws_db_instance` | 1 | RDS PostgreSQL instance |
| `aws_db_subnet_group` | 1 | RDS subnet group |
| `aws_iam_role` | 1 | EC2 instance role |
| `aws_iam_role_policy_attachment` | 1 | SSM policy attachment |
| `aws_iam_instance_profile` | 1 | Instance profile for EC2 |
| `random_password` | 1 | RDS master password |

**Total:** 31 Terraform-managed resources

## Network Design

### Subnet Configuration

| Subnet | CIDR | AZ | Route Table | Purpose |
|--------|------|----|--------------| --------|
| Public | 10.40.0.0/24 | us-east-1a | 0.0.0.0/0 → IGW | NAT Gateway |
| Application | 10.40.1.0/24 | us-east-1a | 0.0.0.0/0 → NAT | EC2 instance |
| Database A | 10.40.10.0/24 | us-east-1a | No default route | RDS primary |
| Database B | 10.40.11.0/24 | us-east-1b | No default route | RDS subnet group |

### Route Tables

![VPC Route Tables](evidence/07-vpc-route-tables.png)

**Public Route Table:**
- `10.40.0.0/16` → local
- `0.0.0.0/0` → Internet Gateway

**Private Application Route Table:**
- `10.40.0.0/16` → local
- `0.0.0.0/0` → NAT Gateway
- S3 prefix list → S3 Gateway Endpoint

**Private Database Route Table:**
- `10.40.0.0/16` → local (no internet route)

## Security Groups

| Security Group | Inbound | Outbound |
|----------------|---------|----------|
| EC2 | None | TCP 5432 → RDS SG, TCP 443 → 0.0.0.0/0, TCP 443 → S3 prefix list |
| RDS | TCP 5432 ← EC2 SG | None |

Security groups reference each other by ID, not CIDR blocks. No SSH or RDP access is configured.

**EC2 Security Group Rules:**
- Egress TCP 5432 to RDS security group (database connectivity)
- Egress TCP 443 to 0.0.0.0/0 via NAT Gateway (SSM endpoints, package updates)
- Egress TCP 443 to S3 prefix list via Gateway Endpoint (S3 access without NAT)

**RDS Security Group Rules:**
- Ingress TCP 5432 from EC2 security group only

![RDS Security Group](evidence/06-rds-security-group.png)

## EC2 Instance Configuration

The EC2 instance runs in a private subnet with no public IP address. All access is provided through AWS Systems Manager Session Manager.

### Instance Details

| Setting | Value |
|---------|-------|
| Instance Type | t3.micro |
| AMI | Amazon Linux 2023 (x86_64) |
| Subnet | Private application (10.40.1.0/24) |
| Public IP | None |
| SSM Agent | 3.3.5828.0 |
| PostgreSQL Client | 16.16 |
| EBS Volume | 8 GB gp3, encrypted |
| IMDSv2 | Required (hop limit = 1) |

### SSM Managed Instance

The EC2 instance registers with Systems Manager and appears as a managed instance:

![SSM Managed Instance Online](evidence/05-ssm-managed-instance-online.png)

### EC2 Instance Details

![EC2 Private Instance - Details](evidence/04_1-ec2-private-instance.png)

![EC2 Private Instance - Networking](evidence/04_2-ec2-private-instance.png)

### SSM Session Manager Access

Connect to the EC2 instance without SSH:

```bash
# Get the connection command from Terraform output
terraform output ssm_connection_command

# Or connect directly
aws ssm start-session --target <instance-id> --region us-east-1
```

**Requirements for SSM Session Manager:**
- EC2 IAM role includes `AmazonSSMManagedInstanceCore` policy
- EC2 has outbound HTTPS (443) access to SSM endpoints via NAT Gateway
- AWS CLI with Session Manager plugin installed locally

### User Data Script

The instance user data script:
1. Updates system packages via dnf
2. Installs PostgreSQL 16 client
3. Creates a database connection test script at `/home/ec2-user/test-db-connection.sh`
4. Logs all output to `/var/log/user-data.log`

## RDS PostgreSQL Configuration

### Instance Details

| Setting | Value |
|---------|-------|
| Engine | PostgreSQL |
| Engine Version | 16.13 |
| Instance Class | db.t4g.micro |
| Storage | 20 GB gp2, encrypted |
| Multi-AZ | No (Single-AZ) |
| Publicly Accessible | No |
| Database Name | appdb |
| Port | 5432 |
| Backup Retention | 1 day |
| Deletion Protection | Disabled |
| Performance Insights | Disabled |

![RDS Configuration](evidence/02-rds-configuration.png)

### Private Connectivity

The RDS instance is deployed in private database subnets with no route to the internet. It is accessible only from the EC2 application instance via security group rules.

![RDS Private Connectivity - Overview](evidence/03_1-rds-private-connectivity.png)

![RDS Private Connectivity - Details](evidence/03_2-rds-private-connectivity.png)

### Backup Retention Configuration

The backup retention period is set to 1 day. During this deployment, an initial configuration of 7 days was rejected by AWS due to account-level restrictions. See [Troubleshooting](#rds-creation-failed-with-freetierrestrictionerror) for details.

## Deployment Instructions

### Prerequisites

- Terraform CLI 1.8.0 or later
- AWS CLI configured with appropriate credentials
- AWS CLI Session Manager plugin installed
- Review cost considerations before deployment

### Phase 1: Deploy Networking and EC2

```bash
cd projects/04-private-database

# Copy and configure variables
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values
# Set enable_rds = false for initial deployment

# Initialize and deploy
terraform init
terraform plan
terraform apply
```

### Phase 2: Validate EC2 and SSM Access

```bash
# Get the SSM connection command
terraform output ssm_connection_command

# Connect to EC2
aws ssm start-session --target <instance-id> --region us-east-1

# On the EC2 instance, verify user-data completed
cat /var/log/user-data.log
psql --version
```

### Phase 3: Enable RDS

```bash
# Edit terraform.tfvars and set:
enable_rds = true
db_backup_retention_period = 1
```

**Important:** This deployment used `db_backup_retention_period = 1` because a seven-day retention period was rejected by AWS with a FreeTierRestrictionError. To reproduce this deployment, set the backup retention to 1 day in `terraform.tfvars`.

Account restrictions vary. One day is not necessarily a universal AWS Free Plan limit, but it was required for this specific deployment. If your account allows longer retention periods, you may use a higher value.

```bash
# Deploy RDS (takes 5-10 minutes)
terraform plan
terraform apply
```

### Phase 4: Test Database Connectivity

**On your local workstation:**

```bash
# Get RDS endpoint from Terraform outputs
terraform output rds_address

# Securely retrieve and copy the RDS password to clipboard (macOS)
terraform output -raw rds_password | pbcopy
# IMPORTANT: Clear clipboard after use with: pbcopy < /dev/null

# Start SSM session to EC2
aws ssm start-session --target <instance-id> --region us-east-1
```

**Inside the SSM session (on EC2):**

```bash
# Run the database connection test script
# Password will be prompted interactively - paste from clipboard
sudo /home/ec2-user/test-db-connection.sh <rds-endpoint> 5432 appdb dbadmin
```

**Security notes:**
- Do not echo or print the RDS password in the terminal
- The test script prompts for password interactively via psql
- Clear clipboard after pasting: `pbcopy < /dev/null` (macOS)
- For Linux, use equivalent clipboard commands or type the password manually

### Terraform Deployment Output

The infrastructure was deployed in multiple Terraform apply phases:
1. Initial apply: 28 resources created (networking, EC2, security groups)
2. Second apply: 2 additional resources created; RDS creation rejected with FreeTierRestrictionError
3. Final apply: 1 RDS instance created successfully after reducing backup retention to 1 day

Total managed resources: 31

![Terraform Deployment](evidence/08-terraform-deployment.png)

## Validation Results

### EC2-to-RDS PostgreSQL Connection Test

The database connection was validated by executing SQL queries from the EC2 instance via SSM Session Manager.

**Test Commands:**
```sql
SELECT version();
SELECT current_database(), current_user, inet_server_addr(), inet_server_port();
```

**Results:**

| Query | Result |
|-------|--------|
| PostgreSQL Version | PostgreSQL 16.13 on aarch64-unknown-linux-gnu |
| Current Database | appdb |
| Current User | dbadmin |
| Server Address | Private IP in 10.40.10.0/24 subnet |
| Server Port | 5432 |

![PostgreSQL Connection Success](evidence/01-postgresql-connection-success.png)

### Validation Checklist

| Test | Expected | Result |
|------|----------|--------|
| EC2 SSM Session Manager access | Session connects | ✅ Passed |
| EC2 user-data completion | PostgreSQL client installed | ✅ Passed |
| EC2 outbound connectivity via NAT | dnf update and package installation succeed | ✅ Passed |
| SSM Agent registration | Instance appears in Systems Manager | ✅ Passed |
| RDS private deployment | No public IP, not publicly accessible | ✅ Passed |
| EC2 to RDS connectivity | psql connects on port 5432 | ✅ Passed |
| SQL query execution | SELECT version() returns result | ✅ Passed |
| Security group isolation | RDS only accessible from EC2 SG | ✅ Passed |

**Outbound connectivity evidence:** The EC2 user-data script successfully ran `dnf update` and installed PostgreSQL 16 client from Amazon Linux repositories, confirming NAT Gateway connectivity to external package mirrors and SSM endpoints.

## Inputs

| Name | Description | Type | Default |
|------|-------------|------|---------|
| aws_region | AWS region | string | us-east-1 |
| company_code | Short identifier for naming | string | required |
| company_name | Company name for tagging | string | required |
| vpc_cidr | VPC CIDR block | string | 10.40.0.0/16 |
| public_subnet_cidr | Public subnet CIDR | string | 10.40.0.0/24 |
| application_subnet_cidr | Private application subnet CIDR | string | 10.40.1.0/24 |
| database_subnet_cidrs | Private database subnet CIDRs | list(string) | ["10.40.10.0/24", "10.40.11.0/24"] |
| instance_type | EC2 instance type | string | t3.micro |
| enable_rds | Whether to create RDS instance | bool | false |
| db_instance_class | RDS instance class | string | db.t4g.micro |
| db_allocated_storage | RDS storage in GB | number | 20 |
| db_engine_version | PostgreSQL version | string | 16 |
| db_name | Initial database name | string | appdb |
| db_username | Master username | string | dbadmin |
| db_backup_retention_period | Backup retention days (see note below) | number | 7 |

**Backup Retention Note:** The default value is 7 days, but this deployment used 1 day due to a FreeTierRestrictionError. Your account may have similar restrictions. See [Troubleshooting](#rds-creation-failed-with-freetierrestrictionerror) for details.
| db_deletion_protection | Enable deletion protection | bool | false |
| db_skip_final_snapshot | Skip final snapshot on delete | bool | true |

See `variables.tf` for the complete list with validations.

## Outputs

| Name | Description |
|------|-------------|
| vpc_id | VPC identifier |
| vpc_cidr | VPC CIDR block |
| public_subnet_id | Public subnet identifier |
| application_subnet_id | Private application subnet identifier |
| database_subnet_ids | Private database subnet identifiers |
| nat_gateway_id | NAT Gateway identifier |
| nat_gateway_public_ip | NAT Gateway public IP |
| s3_endpoint_id | S3 Gateway Endpoint identifier |
| ec2_instance_id | EC2 instance identifier |
| ec2_private_ip | EC2 private IP address |
| ec2_security_group_id | EC2 security group identifier |
| rds_security_group_id | RDS security group identifier |
| rds_endpoint | RDS connection endpoint (when enabled) |
| rds_address | RDS hostname (when enabled) |
| rds_port | RDS port (when enabled) |
| rds_database_name | Initial database name (when enabled) |
| rds_username | Master username (when enabled) |
| rds_password | Master password (sensitive, when enabled) |
| ssm_connection_command | AWS CLI command to connect via SSM |

## Cost Considerations

**This deployment incurs AWS charges. Destroy the infrastructure after testing.**

### AWS Free Plan vs. Legacy Free Tier

AWS offers different promotional programs depending on account age and type:

**Current Free Plan (newer accounts):**
- Up to six months duration
- Up to $200 in promotional credits
- Credits are consumed by metered services including NAT Gateway, public IPv4, EC2, and RDS
- Some features may be restricted (e.g., RDS backup retention limits encountered in this deployment)

**Legacy 12-Month Free Tier (eligible older accounts):**
- 750 hours/month of specific EC2 and RDS instance types
- 20 GB of RDS storage
- Eligibility depends on account creation date and previous usage

**Important:** This documentation cannot determine which program applies to your account. Check the AWS Billing console before deployment to verify your account's specific credits, usage allowances, and restrictions.

### NAT Gateway (Temporary)

The NAT Gateway is intentionally included for this temporary lab and must be destroyed after testing.

| Charge Type | Rate (us-east-1) | Notes |
|-------------|------------------|-------|
| Hourly | $0.045/hour | Each partial hour is billed as a full hour |
| Data processing | $0.045/GB | Charged for data processed through the NAT Gateway |

Running continuously: ~$32/month (hourly only, excluding data processing).

NAT Gateway charges consume promotional credits on Free Plan accounts.

### Public IPv4 Address

| Charge Type | Rate | Notes |
|-------------|------|-------|
| Elastic IP (attached to NAT Gateway) | $0.005/hour | Charged while the Elastic IP exists |

Running continuously: ~$3.60/month.

Public IPv4 charges consume promotional credits on Free Plan accounts.

### S3 Gateway Endpoint

The S3 Gateway VPC Endpoint has **no hourly charge and no data-processing charge**. Data transferred to S3 through the Gateway Endpoint is not charged at the endpoint level (standard S3 request and storage charges still apply).

### Other Resources

| Resource | Estimated Cost | Notes |
|----------|----------------|-------|
| EC2 t3.micro | ~$8/month | On-demand pricing; may consume Free Plan credits |
| RDS db.t4g.micro | ~$12/month | On-demand pricing; may consume Free Plan credits |
| RDS storage (20GB gp2) | ~$2.30/month | $0.115/GB-month |
| EBS gp3 (8GB) | ~$0.64/month | $0.08/GB-month |

### Cost Management

- Monitor credit consumption in AWS Billing console
- Set up AWS Budgets alerts for cost thresholds
- Destroy infrastructure when not in use
- NAT Gateway and public IPv4 are significant cost drivers even on promotional accounts

## Security Considerations

### Credential Storage

The RDS master password is generated by Terraform and stored in Terraform state. **Terraform state contains sensitive data and must be protected:**

- Never commit `terraform.tfstate` to version control
- Use remote state with encryption (S3 + DynamoDB, Terraform Cloud)
- Restrict access to state storage
- Consider enabling state encryption at rest

For production environments, consider:
- **AWS Secrets Manager** (~$0.40/month per secret + API calls) for automatic credential rotation
- **AWS Systems Manager Parameter Store** (SecureString) as a lower-cost alternative

These options are not enabled by default to avoid unplanned costs in this lab environment.

### Network Isolation

- Database subnets have no route to the internet or NAT Gateway
- RDS is not publicly accessible (`publicly_accessible = false`)
- Security groups use security group references, not CIDR blocks
- No SSH or RDP access is configured
- EC2 has no public IP address

### EC2 Hardening

- IMDSv2 required (hop limit = 1)
- Root EBS volume encrypted
- No public IP assigned
- Minimal IAM permissions (SSM only)
- No inbound security group rules

### RDS Security

- Storage encryption enabled
- Not publicly accessible
- Security group allows only EC2 security group on port 5432
- No outbound security group rules

## Troubleshooting

### RDS Creation Failed with FreeTierRestrictionError

**Problem:** During this deployment, Terraform failed to create the RDS instance with the following error:

```
FreeTierRestrictionError: The specified backup retention period exceeds the
maximum available to free tier customers. To remove all limitations, upgrade
your account plan.
```

**Cause:** The AWS account used for this deployment had a Free Plan restriction that rejected a seven-day backup retention period for RDS. This is a restriction specific to this account and deployment; other AWS accounts may have different limitations.

**Solution:** The backup retention period was changed from 7 days to 1 day in `terraform.tfvars`:

```hcl
db_backup_retention_period = 1
```

After this change, RDS creation succeeded without upgrading the account plan.

**Note:** If you encounter this error:
1. Reduce `db_backup_retention_period` to 1
2. Check your AWS Billing console for account-level restrictions
3. The default value in `variables.tf` is 7 days, which may exceed your account's limits

### SSM Session Manager Not Connecting

1. Verify EC2 instance is running
2. Check EC2 has the SSM IAM role attached
3. Verify NAT Gateway is active and route table is correct
4. Check security group allows outbound HTTPS (443)
5. Wait 2-3 minutes after instance launch for SSM agent registration
6. Verify Session Manager plugin is installed locally: `session-manager-plugin --version`

### User-data Script Failed

```bash
# Check cloud-init logs
cat /var/log/cloud-init-output.log
cat /var/log/user-data.log
```

### RDS Connection Refused

1. Verify RDS instance is in "available" state
2. Check security group allows EC2 → RDS on port 5432
3. Verify RDS endpoint hostname is correct
4. Confirm you're connecting from the EC2 instance (not locally)
5. Verify the password is correct (see [Phase 4: Test Database Connectivity](#phase-4-test-database-connectivity) for secure credential retrieval)

### Common Issues

| Issue | Cause | Solution |
|-------|-------|----------|
| SSM times out | NAT Gateway not ready | Wait for NAT Gateway, verify route table |
| psql: connection refused | Security group misconfiguration | Verify EC2 SG has egress to RDS SG on 5432 |
| psql: host not found | Wrong RDS endpoint | Use `terraform output rds_address` |
| psql: authentication failed | Incorrect password | See [Phase 4: Test Database Connectivity](#phase-4-test-database-connectivity) for secure credential retrieval |
| FreeTierRestrictionError | Account-level restriction | Reduce backup retention to 1 day |

## Evidence

Screenshots from successful deployment and testing:

| Evidence | Description |
|----------|-------------|
| [PostgreSQL Connection Success](evidence/01-postgresql-connection-success.png) | SQL query execution from EC2 to RDS via psql |
| [RDS Configuration](evidence/02-rds-configuration.png) | RDS instance details showing PostgreSQL 16.13, db.t4g.micro |
| [RDS Private Connectivity (1)](evidence/03_1-rds-private-connectivity.png) | RDS connectivity and security configuration |
| [RDS Private Connectivity (2)](evidence/03_2-rds-private-connectivity.png) | RDS network settings showing private deployment |
| [EC2 Private Instance (1)](evidence/04_1-ec2-private-instance.png) | EC2 instance details showing t3.micro, no public IP |
| [EC2 Private Instance (2)](evidence/04_2-ec2-private-instance.png) | EC2 networking showing private subnet placement |
| [SSM Managed Instance](evidence/05-ssm-managed-instance-online.png) | Systems Manager showing EC2 as managed instance |
| [RDS Security Group](evidence/06-rds-security-group.png) | Security group rules for RDS (inbound from EC2 SG only) |
| [VPC Route Tables](evidence/07-vpc-route-tables.png) | Route table configuration showing public, application, and database routes |
| [Terraform Deployment](evidence/08-terraform-deployment.png) | Terraform apply output from final deployment phase |

## Cleanup

**Important:** Destroy this infrastructure after testing to stop NAT Gateway and public IPv4 charges.

```bash
cd projects/04-private-database

# Destroy all resources
terraform destroy
```

Review the destruction plan and confirm. All resources including:
- VPC and subnets
- NAT Gateway and Elastic IP
- EC2 instance
- RDS instance
- Security groups
- IAM roles

will be permanently deleted.

Verify in AWS Console that all resources are deleted:
- EC2 → Instances
- RDS → Databases
- VPC → Your VPCs

## Project Structure

```
projects/04-private-database/
├── evidence/
│   ├── 01-postgresql-connection-success.png
│   ├── 02-rds-configuration.png
│   ├── 03_1-rds-private-connectivity.png
│   ├── 03_2-rds-private-connectivity.png
│   ├── 04_1-ec2-private-instance.png
│   ├── 04_2-ec2-private-instance.png
│   ├── 05-ssm-managed-instance-online.png
│   ├── 06-rds-security-group.png
│   ├── 07-vpc-route-tables.png
│   └── 08-terraform-deployment.png
├── ec2.tf                    # EC2 instance and user data
├── iam.tf                    # IAM role and instance profile
├── locals.tf                 # Naming and common tags
├── outputs.tf                # Output values
├── providers.tf              # AWS provider configuration
├── rds.tf                    # RDS instance and subnet group
├── security-groups.tf        # EC2 and RDS security groups
├── terraform.tfvars.example  # Example configuration
├── variables.tf              # Input variables
├── versions.tf               # Terraform version constraints
├── vpc.tf                    # VPC, subnets, NAT Gateway, routes
└── README.md                 # This file
```

## Related Projects

- [Project 1: Multi-VPC Networking](../01-multi-vpc-networking/) - VPC Peering and cross-VPC connectivity
- [Project 2: High Availability](../02-high-availability/) - ALB, Auto Scaling, multi-AZ deployment
- [Project 3: Static Website](../03-static-website/) - S3, CloudFront, Origin Access Control

---

**Project Status:** Successfully deployed, tested, and validated. EC2-to-RDS PostgreSQL connectivity confirmed. All 31 Terraform-managed resources were destroyed after validation to avoid ongoing costs. Terraform configuration, README, and evidence screenshots are retained in this repository.
