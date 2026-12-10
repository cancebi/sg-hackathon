data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

locals {
  subnets = {
    pub_1  = { cidr = "10.0.1.0/24", az_index = 0 }
    pub_2  = { cidr = "10.0.2.0/24", az_index = 1 }
    priv_1 = { cidr = "10.0.11.0/24", az_index = 0 }
    priv_2 = { cidr = "10.0.12.0/24", az_index = 1 }
  }
}

resource "aws_subnet" "main" {
  for_each = local.subnets

  vpc_id            = aws_vpc.vpc.id
  cidr_block        = each.value.cidr
  availability_zone = data.aws_availability_zones.available.names[each.value.az_index]

  tags = {
    Name = "${var.project_name}-${each.key}"
  }
}

resource "aws_internet_gateway" "internet_gateway" {
  vpc_id = aws_vpc.vpc.id

  tags = {
    Name = "internet-gateway"
  }
}

resource "aws_route_table" "public_route_table" {
  vpc_id = aws_vpc.vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.internet_gateway.id
  }

  tags = {
    Name = "public-route-table"
  }
}

resource "aws_route_table_association" "public" {
  for_each = {
    pub_1 = aws_subnet.main["pub_1"].id
    pub_2 = aws_subnet.main["pub_2"].id
  }

  subnet_id      = each.value
  route_table_id = aws_route_table.public_route_table.id
}

resource "aws_nat_gateway" "main" {
  availability_mode = "regional"
  vpc_id            = aws_vpc.vpc.id

  depends_on = [aws_internet_gateway.internet_gateway]

  tags = {
    Name = "${var.project_name}-nat"
  }
}

resource "aws_route_table" "private_route_table" {
  vpc_id = aws_vpc.vpc.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-private-rt"
  }
}

resource "aws_route_table_association" "private" {
  for_each = {
    priv_1 = aws_subnet.main["priv_1"].id
    priv_2 = aws_subnet.main["priv_2"].id
  }

  subnet_id      = each.value
  route_table_id = aws_route_table.private_route_table.id
}
