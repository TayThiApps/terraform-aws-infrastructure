# Data source for Amazon Linux 2023 x86_64 AMI
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

# EC2 Instance A in VPC A (public subnet for cost-optimized SSM access)
resource "aws_instance" "instance_a" {
  ami                         = data.aws_ami.amazon_linux_2023.id
  instance_type               = "t3.micro"
  subnet_id                   = module.networking.public_subnet_ids[0]
  vpc_security_group_ids      = [module.security_groups_vpc_a.private_instance_sg_id]
  iam_instance_profile        = module.instance_role.instance_profile_name
  associate_public_ip_address = true
  monitoring                  = var.enable_detailed_monitoring

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  user_data = <<-EOF
    #!/bin/bash
    # Update system
    yum update -y
    
    # Ensure SSM agent is running
    systemctl enable amazon-ssm-agent
    systemctl start amazon-ssm-agent
    
    # Install useful tools
    yum install -y htop
    
    # Set hostname
    hostnamectl set-hostname instance-a
  EOF

  tags = merge(local.common_tags, {
    Name = local.instance_a_name
    VPC  = "VPC-A"
  })

  lifecycle {
    ignore_changes = [ami]
  }
}

# EC2 Instance B in VPC B (public subnet for cost-optimized SSM access)
resource "aws_instance" "instance_b" {
  ami                         = data.aws_ami.amazon_linux_2023.id
  instance_type               = "t3.micro"
  subnet_id                   = module.networking_vpc_b.public_subnet_ids[0]
  vpc_security_group_ids      = [module.security_groups_vpc_b.private_instance_sg_id]
  iam_instance_profile        = module.instance_role.instance_profile_name
  associate_public_ip_address = true
  monitoring                  = var.enable_detailed_monitoring

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  user_data = <<-EOF
    #!/bin/bash
    # Update system
    yum update -y
    
    # Ensure SSM agent is running
    systemctl enable amazon-ssm-agent
    systemctl start amazon-ssm-agent
    
    # Install useful tools
    yum install -y htop
    
    # Set hostname
    hostnamectl set-hostname instance-b
  EOF

  tags = merge(local.common_tags, {
    Name = local.instance_b_name
    VPC  = "VPC-B"
  })

  lifecycle {
    ignore_changes = [ami]
  }
}
