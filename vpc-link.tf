##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

resource "aws_api_gateway_vpc_link" "vpc_link" {
  count       = var.rest_vpc_link_arn != "" ? 1 : 0
  name        = var.name_prefix != "" ? "vpc-link-${var.name_prefix}-${local.system_name}" : "vpc-link-${local.system_name}"
  description = "VPC Link for API Gateway - ${local.system_name}"
  target_arns = [var.rest_vpc_link_arn]
  tags = merge({
    Name = var.name_prefix != "" ? "vpc-link-${var.name_prefix}-${local.system_name}" : "vpc-link-${local.system_name}"
  }, local.all_tags)
}

resource "aws_apigatewayv2_vpc_link" "vpc_link" {
  count              = length(var.http_vpc_link) > 0 ? 1 : 0
  name               = var.name_prefix != "" ? "http-link-${var.name_prefix}-${local.system_name}" : "http-link-${local.system_name}"
  security_group_ids = concat(try(var.http_vpc_link.security_group_ids, []), [aws_security_group.apigw_http[0].id])
  subnet_ids         = var.http_vpc_link.subnet_ids
  tags = merge({
    Name = var.name_prefix != "" ? "vpc-link-${var.name_prefix}-${local.system_name}" : "vpc-link-${local.system_name}"
  }, local.all_tags)
}

resource "aws_security_group" "apigw_http" {
  count       = length(var.http_vpc_link) > 0 ? 1 : 0
  name        = var.name_prefix != "" ? "apigw-http-${var.name_prefix}-${local.system_name}-sg" : "apigw-http-${local.system_name}-sg"
  description = "Security Group for API Gateway HTTP VPC Link"
  vpc_id      = var.http_vpc_link.vpc_id
  egress {
    description = "All outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

data "aws_vpc" "apigw_http_vpc" {
  count = length(var.http_vpc_link) > 0 ? 1 : 0
  id    = var.http_vpc_link.vpc_id
}

resource "aws_security_group_rule" "apigw_http_80" {
  count             = length(var.http_vpc_link) > 0 ? 1 : 0
  security_group_id = aws_security_group.apigw_http[0].id
  description       = "HTTP inbound traffic"
  from_port         = 80
  to_port           = 80
  protocol          = "tcp"
  type              = "ingress"
  cidr_blocks       = [data.aws_vpc.apigw_http_vpc[0].cidr_block]
}

resource "aws_security_group_rule" "apigw_http_443" {
  count             = length(var.http_vpc_link) > 0 ? 1 : 0
  security_group_id = aws_security_group.apigw_http[0].id
  description       = "HTTPS inbound traffic"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  type              = "ingress"
  cidr_blocks       = [data.aws_vpc.apigw_http_vpc[0].cidr_block]
}

locals {
  named_links_with_managed_group = {
    for key, link in var.vpc_links_v2 : key => link
    if length(link.security_group_ids) == 0 && length(link.security_groups) == 0
  }
  # Index by link and list position so computed group names can defer to apply.
  named_link_group_lookups = merge([
    for key, link in var.vpc_links_v2 : {
      for index, name in link.security_groups : jsonencode([key, index]) => {
        link_key = key
        name     = name
      }
    }
  ]...)
}

data "aws_subnet" "named_link" {
  for_each = {
    for key, link in var.vpc_links_v2 : key => link
    if length(link.security_group_ids) == 0 || length(link.security_groups) > 0
  }
  id = sort(tolist(each.value.subnet_ids))[0]

  lifecycle {
    postcondition {
      condition     = each.value.vpc_id == null || self.vpc_id == each.value.vpc_id
      error_message = "VPC link ${each.key} must use subnets in its specified vpc_id."
    }
  }
}

data "aws_security_group" "named_link" {
  for_each = local.named_link_group_lookups
  vpc_id   = data.aws_subnet.named_link[each.value.link_key].vpc_id

  filter {
    name   = "group-name"
    values = [replace(replace(each.value.name, "*", "\\*"), "?", "\\?")]
  }

  lifecycle {
    postcondition {
      condition     = self.name == each.value.name
      error_message = "Security group lookup for VPC link ${each.value.link_key} must return the exact EC2 group name ${each.value.name}."
    }
  }
}

resource "aws_security_group" "named_link" {
  for_each = local.named_links_with_managed_group

  name        = "apigw-vpc-link-${each.key}-${local.system_name}"
  description = "Security group for API Gateway VPC link V2"
  vpc_id      = data.aws_subnet.named_link[each.key].vpc_id
  tags        = merge({ Name = "apigw-vpc-link-${each.key}-${local.system_name}" }, local.all_tags)
}

resource "aws_vpc_security_group_egress_rule" "named_link" {
  for_each = aws_security_group.named_link

  security_group_id = each.value.id
  description       = "Allow outbound TCP to IPv4 targets"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 1
  to_port           = 65535
  tags              = local.all_tags
}

resource "aws_apigatewayv2_vpc_link" "named" {
  for_each = var.vpc_links_v2

  name       = "${each.key}-${local.system_name}"
  subnet_ids = each.value.subnet_ids
  security_group_ids = setunion(
    each.value.security_group_ids,
    [for index, _ in each.value.security_groups : data.aws_security_group.named_link[jsonencode([each.key, index])].id],
    # Attach the managed group after its outbound rule is ready.
    try([aws_vpc_security_group_egress_rule.named_link[each.key].security_group_id], [])
  )
  tags = merge({ Name = "${each.key}-${local.system_name}" }, local.all_tags)
}
