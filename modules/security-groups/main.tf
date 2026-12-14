# Security group for private EC2 instances
resource "aws_security_group" "private_instance" {
  name_prefix = "${var.name_prefix}-private-instance-"
  description = "Security group for private EC2 instances"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-private-instance-sg"
  })
}

# Ingress: Allow ICMP (ping) from own VPC
resource "aws_vpc_security_group_ingress_rule" "icmp_from_vpc" {
  security_group_id = aws_security_group.private_instance.id
  description       = "ICMP from VPC"

  ip_protocol = "icmp"
  from_port   = -1
  to_port     = -1
  cidr_ipv4   = var.vpc_cidr
}

# Ingress: Allow ICMP (ping) from peer VPC
resource "aws_vpc_security_group_ingress_rule" "icmp_from_peer_vpc" {
  security_group_id = aws_security_group.private_instance.id
  description       = "ICMP from peer VPC"

  ip_protocol = "icmp"
  from_port   = -1
  to_port     = -1
  cidr_ipv4   = var.peer_vpc_cidr
}

# Ingress: Allow SSH from own VPC only (not public)
resource "aws_vpc_security_group_ingress_rule" "ssh_from_vpc" {
  security_group_id = aws_security_group.private_instance.id
  description       = "SSH from VPC"

  ip_protocol = "tcp"
  from_port   = 22
  to_port     = 22
  cidr_ipv4   = var.vpc_cidr
}

# Egress: Allow HTTPS for Systems Manager, yum updates
resource "aws_vpc_security_group_egress_rule" "https_to_internet" {
  security_group_id = aws_security_group.private_instance.id
  description       = "HTTPS to internet"

  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443
  cidr_ipv4   = "0.0.0.0/0"
}

# Egress: Allow all traffic to own VPC
resource "aws_vpc_security_group_egress_rule" "all_to_vpc" {
  security_group_id = aws_security_group.private_instance.id
  description       = "All traffic to VPC"

  ip_protocol = "-1"
  cidr_ipv4   = var.vpc_cidr
}

# Egress: Allow all traffic to peer VPC
resource "aws_vpc_security_group_egress_rule" "all_to_peer_vpc" {
  security_group_id = aws_security_group.private_instance.id
  description       = "All traffic to peer VPC"

  ip_protocol = "-1"
  cidr_ipv4   = var.peer_vpc_cidr
}
