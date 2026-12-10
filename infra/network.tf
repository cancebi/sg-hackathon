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