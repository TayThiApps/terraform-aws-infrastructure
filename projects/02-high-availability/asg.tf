# Launch Template
resource "aws_launch_template" "this" {
  name = local.launch_template_name

  image_id      = data.aws_ami.amazon_linux_2023.id
  instance_type = var.instance_type

  iam_instance_profile {
    name = module.instance_role.instance_profile_name
  }

  network_interfaces {
    associate_public_ip_address = true
    security_groups             = [aws_security_group.ec2.id]
  }

  # Require IMDSv2
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  # Root EBS volume: small, encrypted, delete on termination
  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = 8
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  # Basic monitoring (not detailed) to minimize costs
  monitoring {
    enabled = false
  }

  user_data = base64encode(<<-EOF
    #!/bin/bash
    set -e

    # Update system and install Apache
    dnf update -y
    dnf install -y httpd

    # Enable and start Apache
    systemctl enable httpd
    systemctl start httpd

    # Get instance metadata using IMDSv2
    TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
    INSTANCE_ID=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id)
    AZ=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/availability-zone)

    # Create main page showing instance info
    cat > /var/www/html/index.html <<HTML
    <!DOCTYPE html>
    <html>
    <head>
        <title>High Availability Demo</title>
        <style>
            body { font-family: Arial, sans-serif; margin: 40px; background: #f5f5f5; }
            .container { background: white; padding: 30px; border-radius: 8px; max-width: 600px; margin: 0 auto; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }
            h1 { color: #232f3e; }
            .info { background: #f0f0f0; padding: 15px; border-radius: 4px; margin: 10px 0; }
            .label { font-weight: bold; color: #666; }
            .value { color: #232f3e; font-family: monospace; }
        </style>
    </head>
    <body>
        <div class="container">
            <h1>AWS High Availability Demo</h1>
            <div class="info">
                <span class="label">Instance ID:</span>
                <span class="value">$INSTANCE_ID</span>
            </div>
            <div class="info">
                <span class="label">Availability Zone:</span>
                <span class="value">$AZ</span>
            </div>
            <p>Refresh the page to see load balancing in action across Availability Zones.</p>
        </div>
    </body>
    </html>
    HTML

    # Create health check endpoint
    mkdir -p /var/www/html/health
    echo "OK" > /var/www/html/health/index.html

    # Ensure SSM agent is running
    systemctl enable amazon-ssm-agent
    systemctl start amazon-ssm-agent
  EOF
  )

  tag_specifications {
    resource_type = "instance"
    tags = merge(local.common_tags, {
      Name = "${local.name_prefix}-instance"
    })
  }

  tag_specifications {
    resource_type = "volume"
    tags = merge(local.common_tags, {
      Name = "${local.name_prefix}-volume"
    })
  }

  tags = {
    Name = local.launch_template_name
  }
}

# Auto Scaling Group
resource "aws_autoscaling_group" "this" {
  name = local.asg_name

  min_size         = 2
  desired_capacity = 2
  max_size         = 2

  vpc_zone_identifier = module.networking.public_subnet_ids
  target_group_arns   = [aws_lb_target_group.this.arn]

  health_check_type         = "ELB"
  health_check_grace_period = 300

  launch_template {
    id      = aws_launch_template.this.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${local.name_prefix}-instance"
    propagate_at_launch = true
  }
}
