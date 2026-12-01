##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

locals {
  # APIGateway.11 policies that also accept TLS 1.2 clients.
  public_rest_security_policies = {
    REGIONAL = "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09"
    EDGE     = "SecurityPolicy_TLS12_PFS_2025_EDGE"
  }
  rest_domains = {
    for domain in var.apigw_domains : domain.domain_name => merge(domain, {
      endpoint_types = domain.endpoint_type != "" ? [domain.endpoint_type] : var.endpoint_config_types
      certificate_arn = domain.acm_certificate_arn != "" ? domain.acm_certificate_arn : (
        var.acm_certificate_arn != "" ? var.acm_certificate_arn : module.certificates.acm_certificate_arn
      )
    }) if domain.version == 1
  }
  rest_security_policies = {
    for name, domain in local.rest_domains : name => coalesce(
      domain.security_policy,
      var.security_policy,
      try(local.public_rest_security_policies[one(domain.endpoint_types)], "TLS_1_2")
    )
  }
}

resource "aws_apigatewayv2_domain_name" "this" {
  for_each = {
    for domain in var.apigw_domains : domain.domain_name => domain
    if domain.version == 2
  }
  domain_name = format("%s.%s", each.value.domain_name, var.domain_zone)
  domain_name_configuration {
    certificate_arn = each.value.acm_certificate_arn != "" ? each.value.acm_certificate_arn : (
      var.acm_certificate_arn != "" ? var.acm_certificate_arn : module.certificates.acm_certificate_arn
    )
    security_policy = coalesce(each.value.security_policy, var.security_policy, "TLS_1_2")
    endpoint_type   = each.value.endpoint_type != "" ? each.value.endpoint_type : var.endpoint_config_types[0]
    ip_address_type = each.value.ip_address_type
  }
  dynamic "mutual_tls_authentication" {
    for_each = length(each.value.mutual_tls) > 0 ? [1] : []
    content {
      truststore_uri     = each.value.mutual_tls["truststore_uri"]
      truststore_version = try(each.value.mutual_tls["truststore_version"], null)
    }
  }
  tags = merge({
    Name = var.name_prefix != "" ? format("apigw-%s-%s-%s", var.name_prefix, each.value.domain_name, local.system_name) : format("apigw-%s-%s", each.value.domain_name, local.system_name)
    },
  local.all_tags)
  depends_on = [
    module.certificates
  ]
}

resource "aws_api_gateway_domain_name" "this" {
  for_each = local.rest_domains

  domain_name              = format("%s.%s", each.key, var.domain_zone)
  certificate_arn          = contains(each.value.endpoint_types, "REGIONAL") ? null : each.value.certificate_arn
  regional_certificate_arn = contains(each.value.endpoint_types, "REGIONAL") ? each.value.certificate_arn : null
  security_policy          = local.rest_security_policies[each.key]
  endpoint_access_mode = startswith(local.rest_security_policies[each.key], "SecurityPolicy_") ? (
    coalesce(each.value.endpoint_access_mode, "BASIC")
  ) : null
  endpoint_configuration {
    types = each.value.endpoint_types
  }
  lifecycle {
    precondition {
      condition     = each.value.endpoint_access_mode == null || startswith(local.rest_security_policies[each.key], "SecurityPolicy_")
      error_message = "endpoint_access_mode requires an enhanced REST domain security policy (SecurityPolicy_*)."
    }
  }
  tags = merge({
    Name = var.name_prefix != "" ? format("apigw-%s-%s-%s", var.name_prefix, each.value.domain_name, local.system_name) : format("apigw-%s-%s", each.value.domain_name, local.system_name)
    },
  local.all_tags)
}

resource "aws_api_gateway_account" "this" {
  count               = var.cloudwatch_role_enabled ? 1 : 0
  cloudwatch_role_arn = aws_iam_role.cloudwatch[count.index].arn
}
