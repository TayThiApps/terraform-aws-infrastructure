# Project 2: High Availability Architecture

## Overview

This project demonstrates a production-style AWS High Availability architecture using Terraform. The infrastructure distributes web traffic across multiple EC2 instances in different Availability Zones using an Application Load Balancer, with automatic replacement of unhealthy instances via Auto Scaling.

**Objectives:**
- Deploy a highly available web application across two Availability Zones
- Implement automatic health checking and instance replacement
- Demonstrate load balancing across multiple instances
- Use secure, cost-optimized infrastructure patterns
- Validate auto-healing behavior through deliberate instance termination

**Status:** Successfully deployed, tested, validated, and destroyed. All evidence preserved.

## Architecture

```mermaid
flowchart TB
    Internet((Internet))

    subgraph AWS["AWS Region: us-east-1"]
        subgraph VPC["VPC: 10.30.0.0/16"]
            IGW[Internet Gateway]

            subgraph ALB_Layer["Application Load Balancer"]
                ALB[ALB<br/>HTTP:80<br/>Internet-facing]
                TG[Target Group<br/>Health: /health/<br/>HTTP 200]
            end

            subgraph AZ1["Availability Zone 1"]
                PubSub1[Public Subnet<br/>10.30.0.0/24]
                EC2_1[EC2 Instance<br/>t3.micro<br/>Apache httpd]
            end

            subgraph AZ2["Availability Zone 2"]
                PubSub2[Public Subnet<br/>10.30.2.0/24]
                EC2_2[EC2 Instance<br/>t3.micro<br/>Apache httpd]
            end

            subgraph ASG_Layer["Auto Scaling Group"]
                ASG[ASG<br/>Min: 2 | Desired: 2 | Max: 2<br/>Health Check: ELB]
            end
        end
    end

    Internet --> IGW
    IGW --> ALB
    ALB --> TG
    TG --> EC2_1
    TG --> EC2_2
    ASG -.manages.-> EC2_1
    ASG -.manages.-> EC2_2
    PubSub1 --- EC2_1
    PubSub2 --- EC2_2
```

### Traffic Flow

1. Users access the application via the ALB's public DNS name
2. ALB distributes HTTP requests across healthy EC2 instances
3. Each request may be served by a different instance (round-robin)
4. Health checks on `/health/` ensure only healthy instances receive traffic
5. Auto Scaling Group replaces any instance that fails health checks

## AWS Services and Resources

### Terraform Resources Created

| Resource Type | Count | Purpose |
|---------------|-------|---------|
| `aws_vpc` | 1 | Isolated network (10.30.0.0/16) |
| `aws_subnet` | 4 | 2 public + 2 private subnets |
| `aws_internet_gateway` | 1 | Public internet access |
| `aws_route_table` | 3 | 1 public + 2 private |
| `aws_route_table_association` | 4 | Subnet routing |
| `aws_security_group` | 2 | ALB + EC2 security groups |
| `aws_vpc_security_group_*_rule` | 5 | Ingress/egress rules |
| `aws_lb` | 1 | Application Load Balancer |
| `aws_lb_target_group` | 1 | HTTP target group with health checks |
| `aws_lb_listener` | 1 | HTTP:80 listener |
| `aws_launch_template` | 1 | EC2 configuration template |
| `aws_autoscaling_group` | 1 | Manages EC2 fleet |
| `aws_iam_role` | 1 | EC2 instance role |
| `aws_iam_role_policy_attachment` | 1 | SSM policy attachment |
| `aws_iam_instance_profile` | 1 | Instance profile for EC2 |

### Shared Modules Used

| Module | Path | Purpose |
|--------|------|---------|
| `networking` | `../../modules/networking` | VPC, subnets, IGW, route tables |
| `iam-instance-role` | `../../modules/iam-instance-role` | IAM role with SSM permissions |

## Network Design

### VPC Configuration

| Component | CIDR / Value |
|-----------|--------------|
| VPC | `10.30.0.0/16` |
| Public Subnet AZ-1 | `10.30.0.0/24` |
| Public Subnet AZ-2 | `10.30.2.0/24` |
| Private Subnet AZ-1 | `10.30.1.0/24` (created, unused) |
| Private Subnet AZ-2 | `10.30.3.0/24` (created, unused) |

### Cost Optimization

- **No NAT Gateway:** EC2 instances use public IPs for outbound access
- **No VPC Endpoints:** SSM communicates via public internet
- **Public subnets only:** ALB and EC2 share public subnets

## Application Load Balancer

### Configuration

| Setting | Value |
|---------|-------|
| Type | Application (Layer 7) |
| Scheme | Internet-facing |
| IP address type | IPv4 |
| Subnets | 2 public subnets (multi-AZ) |
| Deletion protection | Disabled |

### Target Group

| Setting | Value |
|---------|-------|
| Protocol | HTTP |
| Port | 80 |
| Health check path | `/health/` |
| Health check protocol | HTTP |
| Healthy threshold | 2 |
| Unhealthy threshold | 2 |
| Timeout | 5 seconds |
| Interval | 30 seconds |
| Success codes | 200 |

### HTTP Listener

| Setting | Value |
|---------|-------|
| Port | 80 |
| Protocol | HTTP |
| Default action | Forward to target group |

## Auto Scaling Group

### Configuration

| Setting | Value |
|---------|-------|
| Minimum capacity | 2 |
| Desired capacity | 2 |
| Maximum capacity | 2 |
| Health check type | ELB |
| Health check grace period | 300 seconds |
| Availability Zones | 2 (automatic distribution) |

### Launch Template

| Setting | Value |
|---------|-------|
| AMI | Amazon Linux 2023 (x86_64, latest) |
| Instance type | t3.micro |
| Public IP | Enabled |
| IMDSv2 | Required |
| EBS volume | 8 GB gp3, encrypted |
| Monitoring | Basic |
| User data | Apache installation + health endpoint |

### User Data Script

The launch template installs and configures:
- Apache HTTP Server (`httpd`) via `dnf`
- Main page displaying Instance ID and Availability Zone (via IMDSv2)
- Health check endpoint at `/health/` returning "OK"
- SSM Agent for remote management

## Security

### Security Groups

**ALB Security Group:**
| Direction | Protocol | Port | Source/Destination |
|-----------|----------|------|-------------------|
| Ingress | TCP | 80 | 0.0.0.0/0 (internet) |
| Egress | TCP | 80 | EC2 Security Group |

**EC2 Security Group:**
| Direction | Protocol | Port | Source/Destination |
|-----------|----------|------|-------------------|
| Ingress | TCP | 80 | ALB Security Group only |
| Egress | TCP | 443 | 0.0.0.0/0 (SSM, updates) |
| Egress | TCP | 80 | 0.0.0.0/0 (package mirrors) |

### Security Features

- **No direct internet access to EC2:** HTTP traffic only allowed from ALB
- **No SSH access:** Instances managed via AWS Systems Manager Session Manager
- **IMDSv2 required:** Protects against SSRF attacks on instance metadata
- **Encrypted EBS:** Root volumes encrypted at rest
- **Least-privilege IAM:** Only SSM permissions granted
- **Security group chaining:** EC2 accepts traffic only from ALB security group

### IAM Configuration

- **Role:** EC2 instance role with `AmazonSSMManagedInstanceCore` managed policy
- **Instance Profile:** Attached to all EC2 instances via launch template
- **Purpose:** Enables Systems Manager Session Manager access without SSH

## Deployment Instructions

### Prerequisites

- Terraform CLI 1.8.0 or later
- AWS CLI configured with appropriate credentials
- AWS account with permissions for VPC, EC2, ELB, IAM, Auto Scaling

### Steps

1. **Navigate to project directory:**
   ```bash
   cd projects/02-high-availability
   ```

2. **Create configuration file:**
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

3. **Edit terraform.tfvars** with your values:
   ```hcl
   company_name = "Your Company"
   company_code = "yourco"
   owner        = "Your Team"
   ```

4. **Initialize Terraform:**
   ```bash
   terraform init
   ```

5. **Review the plan:**
   ```bash
   terraform plan
   ```

6. **Deploy infrastructure:**
   ```bash
   terraform apply
   ```

7. **Get application URL:**
   ```bash
   terraform output application_url
   ```

## Validation and Testing

### Load Balancing Verification

1. Access the application URL in a browser
2. Note the Instance ID and Availability Zone displayed
3. Refresh the page multiple times
4. Observe requests being distributed to different instances/AZs

### Health Check Verification

1. Open AWS Console → EC2 → Target Groups
2. Select the project's target group
3. Verify both instances show "healthy" status
4. Confirm health check path is `/health/`

### Auto Scaling Verification

1. Open AWS Console → EC2 → Auto Scaling Groups
2. Select the project's ASG
3. Verify desired/minimum/maximum capacity is 2
4. Confirm instances are distributed across two AZs

## Auto-Healing Test

The auto-healing capability was validated by deliberately terminating an EC2 instance:

### Test Procedure

1. **Baseline:** Two healthy instances running in the ASG
2. **Action:** Manually terminated one EC2 instance via AWS Console
3. **Observation:**
   - ASG detected the terminated instance
   - Health check marked the instance as unhealthy
   - ASG automatically launched a replacement instance
4. **Result:** Two healthy instances restored within minutes

### Expected Behavior

- ASG maintains desired capacity of 2 instances
- Terminated or unhealthy instances are automatically replaced
- New instances register with the target group
- ALB routes traffic only to healthy instances during replacement

## Troubleshooting

### HTTP 301 Redirect Issue

**Problem:** Initial health checks failed with HTTP 301 responses.

**Cause:** Apache's `mod_dir` module automatically redirects requests for directories without a trailing slash. When the ALB health check requested `/health`, Apache returned a 301 redirect to `/health/`.

**Solution:** Changed the health check path from `/health` to `/health/` in `alb.tf`:

```hcl
health_check {
  path = "/health/"  # Trailing slash prevents 301 redirect
  ...
}
```

**Lesson:** Always use trailing slashes for directory-based health check endpoints when using Apache, or configure Apache to disable directory redirects.

### Common Issues

| Issue | Cause | Solution |
|-------|-------|----------|
| Instances unhealthy | Health check path mismatch | Verify `/health/` endpoint exists |
| No public access | Security group misconfiguration | Check ALB allows HTTP from 0.0.0.0/0 |
| SSM connection fails | Missing IAM role | Verify instance profile attached |
| Instances not launching | Subnet misconfiguration | Verify public subnets have IGW route |

## Evidence

Screenshots from successful deployment and testing:

| Evidence | Description |
|----------|-------------|
| [Application AZ-1](docs/screenshots/01-application-az-1a.png) | Web page served from Availability Zone us-east-1a |
| [Application AZ-2](docs/screenshots/02-application-az-1b.png) | Web page served from Availability Zone us-east-1b |
| [Target Group Healthy](docs/screenshots/03-target-group-healthy.png) | Both instances healthy in target group |
| [ASG Baseline (1)](docs/screenshots/04-autoscaling-baseline-two-healthy-instances_1.png) | Auto Scaling Group with two healthy instances |
| [ASG Baseline (2)](docs/screenshots/04-autoscaling-baseline-two-healthy-instances_2.png) | Instance details showing multi-AZ distribution |
| [Terraform Apply](docs/screenshots/05-terraform-apply-success.png) | Successful terraform apply output |
| [Auto-Healing](docs/screenshots/06-auto-healing-replacement-launched_1.png) | Replacement instance launched after termination |
| [Final State](docs/screenshots/07-final-two-healthy-instances.png) | Two healthy instances after auto-healing |

## Cleanup

**Important:** Destroy all resources when testing is complete to avoid ongoing costs.

```bash
cd projects/02-high-availability
terraform destroy
```

Review the destruction plan and confirm. All resources including:
- EC2 instances
- Application Load Balancer
- Target Group
- Security Groups
- VPC and subnets
- IAM roles

will be permanently deleted.

## Cost Considerations

This infrastructure incurs hourly charges when deployed. Estimated costs for `us-east-1`:

| Resource | Estimated Rate | Notes |
|----------|----------------|-------|
| Application Load Balancer | ~$0.0225/hour | Base charge |
| ALB LCU | Variable | Based on connections, bandwidth, rules |
| EC2 (2× t3.micro) | ~$0.0208/hour | $0.0104 each |
| Public IPv4 (4×) | ~$0.02/hour | 2 ALB + 2 EC2 |
| EBS (2× 8GB gp3) | ~$0.0022/hour | Storage |

**Estimated baseline:** ~$0.065/hour (~$1.55/day) excluding LCU charges

**Cost optimization applied:**
- No NAT Gateway (saves ~$0.045/hour + data transfer)
- No VPC Endpoints (saves ~$0.03/hour)
- Basic monitoring (no detailed CloudWatch)
- Small EBS volumes (8 GB)

**Recommendation:** Keep deployments short-lived for testing and development. Destroy infrastructure when not in use.

## Project Structure

```
projects/02-high-availability/
├── docs/
│   └── screenshots/
│       ├── 01-application-az-1a.png
│       ├── 02-application-az-1b.png
│       ├── 03-target-group-healthy.png
│       ├── 04-autoscaling-baseline-two-healthy-instances_1.png
│       ├── 04-autoscaling-baseline-two-healthy-instances_2.png
│       ├── 05-terraform-apply-success.png
│       ├── 06-auto-healing-replacement-launched_1.png
│       └── 07-final-two-healthy-instances.png
├── alb.tf                    # ALB, Target Group, Listener
├── asg.tf                    # Launch Template, Auto Scaling Group
├── iam.tf                    # IAM module invocation
├── locals.tf                 # Naming and tagging
├── main.tf                   # Data sources
├── network.tf                # Networking module invocation
├── outputs.tf                # Output values
├── providers.tf              # AWS provider
├── security-groups.tf        # ALB and EC2 security groups
├── terraform.tfvars.example  # Example configuration
├── variables.tf              # Input variables
├── versions.tf               # Terraform version constraints
└── README.md                 # This file
```

## Limitations

- HTTP only (no HTTPS/TLS)
- Fixed capacity (no auto-scaling policies)
- No CloudWatch alarms
- No ALB access logs
- Local Terraform state
- Private subnets created but unused

## Future Enhancements

- Add HTTPS with ACM certificate
- Implement CPU-based auto-scaling policies
- Add CloudWatch alarms for monitoring
- Enable ALB access logs to S3
- Add Route 53 DNS alias record
- Implement blue/green deployments
- Add remote Terraform state

---

**Project Status:** Implementation complete. Infrastructure was successfully deployed, tested (including auto-healing validation), and destroyed. Evidence preserved in `docs/screenshots/`.
