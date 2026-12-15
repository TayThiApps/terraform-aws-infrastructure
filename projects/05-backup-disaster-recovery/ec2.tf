# -----------------------------------------------------------------------------
# EC2 Instance for EBS Backup Testing
# -----------------------------------------------------------------------------
# - t4g.micro with Amazon Linux 2023 ARM64
# - Public subnet with auto-assigned public IP for SSM access
# - No SSH access - SSM Session Manager only
# - Encrypted root and data volumes
# - User data installs nvme-cli for device identification
# -----------------------------------------------------------------------------

resource "aws_instance" "backup_test" {
  count = var.enable_ec2 ? 1 : 0

  ami                    = data.aws_ami.amazon_linux_2023_arm64[0].id
  instance_type          = var.instance_type
  subnet_id              = data.aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.ec2[0].id]
  iam_instance_profile   = module.ec2_role[0].instance_profile_name

  # Public IP required for SSM access via HTTPS (no NAT Gateway)
  associate_public_ip_address = true

  # User data: install nvme-cli for device identification
  # No dnf update per requirements
  user_data = <<-EOF
    #!/bin/bash
    set -e
    exec > >(tee /var/log/user-data.log) 2>&1

    echo "Installing nvme-cli for EBS device identification..."
    dnf install -y nvme-cli

    # Create mount point for data volume
    mkdir -p /mnt/data

    echo "User data completed at $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  EOF

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size
    encrypted             = true
    delete_on_termination = true

    tags = {
      Name = "${local.name_prefix}-root"
    }
  }

  # IMDSv2 required for security
  metadata_options {
    http_tokens                 = "required"
    http_endpoint               = "enabled"
    http_put_response_hop_limit = 1
  }

  tags = {
    Name = "${local.name_prefix}-ec2"
  }

  depends_on = [
    module.ec2_role
  ]
}

# -----------------------------------------------------------------------------
# EBS Data Volume for Backup Testing
# -----------------------------------------------------------------------------
# Separate volume to demonstrate snapshot/restore workflow.
# Attached as /dev/sdf, appears as NVMe device on Nitro instances.
# -----------------------------------------------------------------------------

resource "aws_ebs_volume" "data" {
  count = var.enable_ec2 ? 1 : 0

  availability_zone = data.aws_subnet.public.availability_zone
  size              = var.data_volume_size
  type              = "gp3"
  encrypted         = true

  tags = {
    Name    = "${local.name_prefix}-data"
    Purpose = "backup-testing"
  }
}

resource "aws_volume_attachment" "data" {
  count = var.enable_ec2 ? 1 : 0

  device_name = "/dev/sdf"
  volume_id   = aws_ebs_volume.data[0].id
  instance_id = aws_instance.backup_test[0].id

  # Allow clean unmount before detach
  force_detach = false
}
