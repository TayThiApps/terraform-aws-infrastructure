# Get latest Amazon Linux 2023 AMI
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-kernel-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# EC2 Instance in private application subnet
resource "aws_instance" "application" {
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.application.id
  vpc_security_group_ids = [aws_security_group.ec2.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2.name

  # No public IP - access via SSM Session Manager through NAT Gateway
  associate_public_ip_address = false

  # AWS provider handles base64 encoding internally
  # Only ${...} sequences need escaping as $${...} for literal shell syntax
  user_data = <<-EOF
    #!/bin/bash
    exec > >(tee /var/log/user-data.log | logger -t user-data -s 2>/dev/console) 2>&1
    set -ex

    echo "Starting user-data script at $(date)"

    # Update system packages
    echo "Updating system packages..."
    if ! dnf update -y; then
      echo "ERROR: Failed to update system packages"
      exit 1
    fi

    # Install PostgreSQL 16 client
    # Amazon Linux 2023 provides postgresql16 in the default repositories
    echo "Installing PostgreSQL 16 client..."
    if ! dnf install -y postgresql16; then
      echo "ERROR: Failed to install PostgreSQL client"
      exit 1
    fi

    # Verify PostgreSQL client installation
    if ! command -v psql &> /dev/null; then
      echo "ERROR: psql command not found after installation"
      exit 1
    fi
    echo "PostgreSQL client version: $(psql --version)"

    # Create database connection test script
    cat > /home/ec2-user/test-db-connection.sh << 'SCRIPT'
    #!/bin/bash
    # Database connection test script
    # Usage: ./test-db-connection.sh <host> <port> <database> <username>
    # Password will be prompted interactively

    set -e

    HOST="$${1:-localhost}"
    PORT="$${2:-5432}"
    DATABASE="$${3:-appdb}"
    USERNAME="$${4:-dbadmin}"

    echo "============================================"
    echo "PostgreSQL Connection Test"
    echo "============================================"
    echo "Host:     $HOST"
    echo "Port:     $PORT"
    echo "Database: $DATABASE"
    echo "Username: $USERNAME"
    echo "============================================"
    echo ""
    echo "You will be prompted for the password."
    echo ""

    # Test connection (password prompted via terminal)
    psql -h "$HOST" -p "$PORT" -d "$DATABASE" -U "$USERNAME" -c "SELECT version();" -c "SELECT current_database(), current_user, inet_server_addr(), inet_server_port();"

    echo ""
    echo "Connection test completed successfully."
    SCRIPT

    chmod +x /home/ec2-user/test-db-connection.sh
    chown ec2-user:ec2-user /home/ec2-user/test-db-connection.sh

    echo "User-data script completed successfully at $(date)"
  EOF

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 8
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_tokens                 = "required"
    http_endpoint               = "enabled"
    http_put_response_hop_limit = 1
  }

  tags = {
    Name = "${local.name_prefix}-application-ec2"
  }

  # Explicit dependencies for resources Terraform cannot infer:
  # - NAT route must exist before EC2 can reach SSM endpoints
  # - Route table association must be complete for routing to work
  # - IAM policy attachment must complete before instance profile is usable
  # Note: subnet_id, vpc_security_group_ids, and iam_instance_profile create
  # implicit dependencies on their respective resources
  depends_on = [
    aws_route.private_application_nat,
    aws_route_table_association.application,
    aws_iam_role_policy_attachment.ec2_ssm
  ]
}
