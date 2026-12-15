# VPC
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${local.name_prefix}-vpc"
  }
}

# Internet Gateway
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-igw"
  }
}

# Public Subnet (AZ-A) - for NAT Gateway
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = local.az_a
  map_public_ip_on_launch = false

  tags = {
    Name = "${local.name_prefix}-public-subnet"
    Tier = "public"
  }
}

# Private Application Subnet (AZ-A) - for EC2
resource "aws_subnet" "application" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.application_subnet_cidr
  availability_zone = local.az_a

  tags = {
    Name = "${local.name_prefix}-application-subnet"
    Tier = "private"
  }
}

# Private Database Subnet A (AZ-A) - primary database subnet
resource "aws_subnet" "database_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.database_subnet_cidrs[0]
  availability_zone = local.az_a

  tags = {
    Name = "${local.name_prefix}-database-subnet-a"
    Tier = "database"
  }
}

# Private Database Subnet B (AZ-B) - required for RDS subnet group
resource "aws_subnet" "database_b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.database_subnet_cidrs[1]
  availability_zone = local.az_b

  tags = {
    Name = "${local.name_prefix}-database-subnet-b"
    Tier = "database"
  }
}

# Elastic IP for NAT Gateway
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "${local.name_prefix}-nat-eip"
  }

  depends_on = [aws_internet_gateway.main]
}

# NAT Gateway in public subnet (AZ-A)
resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id

  tags = {
    Name = "${local.name_prefix}-nat-gw"
  }

  # NAT Gateway requires:
  # - Internet Gateway for outbound connectivity
  # - Public route to IGW for return traffic
  # - Public subnet route table association
  depends_on = [
    aws_internet_gateway.main,
    aws_route.public_internet,
    aws_route_table_association.public
  ]
}

# Public Route Table
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-public-rt"
  }
}

# Public route to Internet Gateway
resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

# Associate public subnet with public route table
resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Private Application Route Table (with NAT Gateway)
resource "aws_route_table" "private_application" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-private-application-rt"
  }
}

# Private application route to NAT Gateway
resource "aws_route" "private_application_nat" {
  route_table_id         = aws_route_table.private_application.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.main.id
}

# Associate application subnet with private application route table
resource "aws_route_table_association" "application" {
  subnet_id      = aws_subnet.application.id
  route_table_id = aws_route_table.private_application.id
}

# Private Database Route Table (isolated - no internet access)
resource "aws_route_table" "private_database" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-private-database-rt"
  }
}

# Associate database subnet A with private database route table
resource "aws_route_table_association" "database_a" {
  subnet_id      = aws_subnet.database_a.id
  route_table_id = aws_route_table.private_database.id
}

# Associate database subnet B with private database route table
resource "aws_route_table_association" "database_b" {
  subnet_id      = aws_subnet.database_b.id
  route_table_id = aws_route_table.private_database.id
}

# S3 Gateway Endpoint (no hourly or data-processing charges)
# Associated with private application route table for EC2 S3 access
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.${var.aws_region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private_application.id]

  tags = {
    Name = "${local.name_prefix}-s3-endpoint"
  }
}
