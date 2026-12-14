# ALB Security Group
resource "aws_security_group" "alb" {
  name_prefix = "${local.name_prefix}-alb-"
  description = "Security group for Application Load Balancer"
  vpc_id      = module.networking.vpc_id

  tags = {
    Name = "${local.name_prefix}-alb-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# ALB ingress: HTTP from internet
resource "aws_vpc_security_group_ingress_rule" "alb_http_ingress" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP from internet"

  ip_protocol = "tcp"
  from_port   = 80
  to_port     = 80
  cidr_ipv4   = "0.0.0.0/0"
}

# ALB egress: HTTP to EC2 security group only
resource "aws_vpc_security_group_egress_rule" "alb_http_to_ec2" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP to EC2 instances"

  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.ec2.id
}

# EC2 Security Group
resource "aws_security_group" "ec2" {
  name_prefix = "${local.name_prefix}-ec2-"
  description = "Security group for EC2 instances in Auto Scaling Group"
  vpc_id      = module.networking.vpc_id

  tags = {
    Name = "${local.name_prefix}-ec2-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# EC2 ingress: HTTP from ALB security group only
resource "aws_vpc_security_group_ingress_rule" "ec2_http_from_alb" {
  security_group_id = aws_security_group.ec2.id
  description       = "HTTP from ALB only"

  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.alb.id
}

# EC2 egress: HTTPS to internet for SSM and package updates
resource "aws_vpc_security_group_egress_rule" "ec2_https_egress" {
  security_group_id = aws_security_group.ec2.id
  description       = "HTTPS to internet for SSM and updates"

  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443
  cidr_ipv4   = "0.0.0.0/0"
}

# EC2 egress: HTTP to internet for package mirrors that use HTTP
resource "aws_vpc_security_group_egress_rule" "ec2_http_egress" {
  security_group_id = aws_security_group.ec2.id
  description       = "HTTP to internet for package mirrors"

  ip_protocol = "tcp"
  from_port   = 80
  to_port     = 80
  cidr_ipv4   = "0.0.0.0/0"
}
