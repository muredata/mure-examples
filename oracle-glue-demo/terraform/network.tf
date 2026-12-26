# One Availability Zone: Oracle and the Glue ingest job in a private subnet, and a NAT gateway
# in a public one for outbound traffic.

data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  az = data.aws_availability_zones.available.names[0]
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "vpc-${local.basename}" }
}

resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 4, 0) # 10.0.0.0/20
  availability_zone = local.az
  tags              = { Name = "snet-${local.basename}-public" }
}

resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 4, 1) # 10.0.16.0/20
  availability_zone = local.az
  tags              = { Name = "snet-${local.basename}-private" }
}

# --- Outbound internet ---------------------------------------------------------------

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "igw-${local.basename}" }
}

resource "aws_eip" "nat" {
  domain     = "vpc"
  tags       = { Name = "eip-${local.basename}-nat" }
  depends_on = [aws_internet_gateway.main]
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id
  tags          = { Name = "nat-${local.basename}" }
  depends_on    = [aws_route_table_association.public]
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "rtb-${local.basename}-public" }

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "rtb-${local.basename}-private" }

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

# S3 traffic skips the NAT gateway. This endpoint is free.
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.${var.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]
  tags              = { Name = "vpce-${local.basename}-s3" }
}

# --- Security groups -----------------------------------------------------------------
# AWS doesn't allow names that start with sg-.

resource "aws_security_group" "glue" {
  name        = "secgrp-${local.basename}-glue"
  description = "Glue ingest job"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "secgrp-${local.basename}-glue" }
}

# Glue requires this rule so that its workers can talk to each other.
resource "aws_vpc_security_group_ingress_rule" "glue_self" {
  security_group_id            = aws_security_group.glue.id
  description                  = "Glue workers"
  ip_protocol                  = "tcp"
  from_port                    = 0
  to_port                      = 65535
  referenced_security_group_id = aws_security_group.glue.id
}

resource "aws_vpc_security_group_egress_rule" "glue" {
  security_group_id = aws_security_group.glue.id
  description       = "Oracle and AWS services"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_security_group" "oracle" {
  name        = "secgrp-${local.basename}-oracle"
  description = "Oracle machine"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "secgrp-${local.basename}-oracle" }
}

resource "aws_vpc_security_group_ingress_rule" "oracle_from_glue" {
  security_group_id            = aws_security_group.oracle.id
  description                  = "Oracle listener, from Glue only"
  ip_protocol                  = "tcp"
  from_port                    = local.oracle_port
  to_port                      = local.oracle_port
  referenced_security_group_id = aws_security_group.glue.id
}

resource "aws_vpc_security_group_egress_rule" "oracle" {
  security_group_id = aws_security_group.oracle.id
  description       = "Oracle download and AWS services"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}
