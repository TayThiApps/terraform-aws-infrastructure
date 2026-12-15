# -----------------------------------------------------------------------------
# Security Group for EC2 - Egress Only (No Inbound Rules)
# -----------------------------------------------------------------------------
# Access is exclusively via SSM Session Manager.
# No SSH, no exposed ports, no inbound traffic allowed.
# -----------------------------------------------------------------------------

resource "aws_security_group" "ec2" {
  count = var.enable_ec2 ? 1 : 0

  name_prefix = "${local.name_prefix}-ec2-"
  description = "Security group for backup/DR EC2 - SSM access only, no inbound"
  vpc_id      = data.aws_vpc.default.id

  tags = {
    Name = "${local.name_prefix}-ec2-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Egress: HTTPS to internet for SSM Session Manager endpoints
resource "aws_vpc_security_group_egress_rule" "ec2_https" {
  count = var.enable_ec2 ? 1 : 0

  security_group_id = aws_security_group.ec2[0].id
  description       = "HTTPS to internet for SSM Session Manager"

  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443
  cidr_ipv4   = "0.0.0.0/0"
}
