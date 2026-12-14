# VPC Peering Connection between VPC A and VPC B
# Provides bi-directional connectivity at zero hourly cost

resource "aws_vpc_peering_connection" "vpc_a_to_vpc_b" {
  vpc_id      = module.networking.vpc_id
  peer_vpc_id = module.networking_vpc_b.vpc_id
  auto_accept = true

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-peering-a-to-b"
  })
}

# Enable DNS resolution for the peering connection
resource "aws_vpc_peering_connection_options" "requester" {
  vpc_peering_connection_id = aws_vpc_peering_connection.vpc_a_to_vpc_b.id

  requester {
    allow_remote_vpc_dns_resolution = true
  }
}

resource "aws_vpc_peering_connection_options" "accepter" {
  vpc_peering_connection_id = aws_vpc_peering_connection.vpc_a_to_vpc_b.id

  accepter {
    allow_remote_vpc_dns_resolution = true
  }
}

# Routes from VPC A private subnets to VPC B
resource "aws_route" "vpc_a_private_to_vpc_b" {
  count = 2

  route_table_id            = module.networking.private_route_table_ids[count.index]
  destination_cidr_block    = var.vpc_b_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.vpc_a_to_vpc_b.id
}

# Routes from VPC B private subnets to VPC A
resource "aws_route" "vpc_b_private_to_vpc_a" {
  count = 2

  route_table_id            = module.networking_vpc_b.private_route_table_ids[count.index]
  destination_cidr_block    = var.vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.vpc_a_to_vpc_b.id
}

# Route from VPC A public subnet to VPC B
resource "aws_route" "vpc_a_public_to_vpc_b" {
  route_table_id            = module.networking.public_route_table_id
  destination_cidr_block    = var.vpc_b_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.vpc_a_to_vpc_b.id
}

# Route from VPC B public subnet to VPC A
resource "aws_route" "vpc_b_public_to_vpc_a" {
  route_table_id            = module.networking_vpc_b.public_route_table_id
  destination_cidr_block    = var.vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.vpc_a_to_vpc_b.id
}
