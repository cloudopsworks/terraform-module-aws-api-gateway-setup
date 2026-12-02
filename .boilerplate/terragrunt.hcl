locals {
  local_vars  = yamldecode(file("./inputs.yaml"))
  spoke_vars  = yamldecode(file(find_in_parent_folders("spoke-inputs.yaml")))
  region_vars = yamldecode(file(find_in_parent_folders("region-inputs.yaml")))
  env_vars    = yamldecode(file(find_in_parent_folders("env-inputs.yaml")))
  global_vars = yamldecode(file(find_in_parent_folders("global-inputs.yaml")))
  {{- if .vpc_link_v2_enabled }}

  vpc_links_v2 = try(local.local_vars.api_gateway.vpc_links_v2, local.local_vars.vpc_links_v2, {})
  dependency_vpc_link = try(
    local.vpc_links_v2[{{ .vpc_linksv2_name | replace "${" "$${" | replace "%{" "%%{" | toJson }}],
    local.local_vars.api_gateway.vpc_link_v2,
    local.local_vars.vpc_link_v2,
    {}
  )
  {{- end }}

  local_tags  = jsondecode(file("./local-tags.json"))
  spoke_tags  = jsondecode(file(find_in_parent_folders("spoke-tags.json")))
  region_tags = jsondecode(file(find_in_parent_folders("region-tags.json")))
  env_tags    = jsondecode(file(find_in_parent_folders("env-tags.json")))
  global_tags = jsondecode(file(find_in_parent_folders("global-tags.json")))

  # The certificate helper requires aws.cross_account even for same-account units.
  cross_account              = try(local.local_vars.cross_account.enabled, local.local_vars.cross_account_acm, false)
  cross_account_alias        = try(local.local_vars.cross_account.alias, "cross_account")
  cross_account_region       = try(local.local_vars.cross_account.region, local.global_vars.default.region)
  cross_account_sts_role_arn = try(local.local_vars.cross_account.sts_role_arn, local.global_vars.default.sts_role_arn)

  tags = merge(
    local.global_tags,
    local.env_tags,
    local.region_tags,
    local.spoke_tags,
    local.local_tags
  )
}
{{ if .acm_enabled }}
dependency "acm" {
  config_path                             = "{{ .acm_path }}"
  mock_outputs_allowed_terraform_commands = ["validate", "destroy"]
  mock_outputs = {
    acm_certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/12345678-1234-1234-1234-123456789012"
  }
}
{{ end }}
{{ if .vpc_link_enabled }}
dependency "vpc_link_nlb" {
  config_path                             = "{{ .vpc_link_path }}"
  mock_outputs_allowed_terraform_commands = ["validate", "destroy"]
  mock_outputs = {
    load_balancer_arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/net/shared-nlb/0123456789abcdef"
  }
}
{{ end }}
{{ if .vpc_link_v2_enabled }}
dependency "vpc" {
  config_path                             = "{{ .vpc_link_v2_path }}"
  mock_outputs_allowed_terraform_commands = ["validate", "destroy"]
  mock_outputs = {
    vpc_id = "vpc-0123456789abcdef0"
    {{ .vpc_linkv2_subnet_type }}_subnets = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
  }
}
{{ end }}
# Route 53 validation uses this provider when cross-account ACM is enabled.
generate "provider_l" {
  path        = "provider.l.tf"
  if_exists   = "overwrite_terragrunt"
  if_disabled = "remove_terragrunt"
  contents    = <<EOF_PROVIDER
provider "aws" {
  alias  = "${local.cross_account_alias}"
  region = "${local.cross_account_region}"

  assume_role {
    role_arn     = "${local.cross_account_sts_role_arn}"
    session_name = "terragrunt"
  }
}
EOF_PROVIDER
}

include "root" {
  path   = find_in_parent_folders("{{ .RootFileName }}")
  expose = true
}

# Configure AWSCC for the primary deployment account. Its assume_role is an object.
generate "provider_awscc" {
  path      = "provider-awscc.g.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "awscc" {
  region = "${try(include.root.locals.region, local.global_vars.default.region)}"
  assume_role = {
    role_arn     = "${try(include.root.locals.sts_role_arn, local.global_vars.default.sts_role_arn)}"
    session_name = "terragrunt"
  }
}
EOF
}

terraform {
  source = "{{ .sourceUrl }}"
}

inputs = {
  is_hub     = {{ .is_hub }}
  org        = local.env_vars.org
  spoke_def  = local.spoke_vars.spoke
  {{- range .requiredVariables }}
  {{- if ne .Name "org" }}
  {{- if eq .Name "domain_zone"}}
  domain_zone = try(local.local_vars.api_gateway.zone, local.local_vars.domain_zone)
  {{- else }}
  {{ .Name }} = local.local_vars.{{ .Name }}
  {{- end }}
  {{- end }}
  {{- end }}
  {{- range .optionalVariables }}
  {{- if not (eq .Name "extra_tags" "is_hub" "spoke_def" "org" "cross_account_acm") }}
  {{- if and $.acm_enabled (eq .Name "acm_certificate_arn") }}
  acm_certificate_arn = dependency.acm.outputs.acm_certificate_arn
  {{- else if eq .Name "rest_vpc_link_arn" }}
  rest_vpc_link_arn = {{ if $.vpc_link_enabled }}dependency.vpc_link_nlb.outputs.load_balancer_arn{{ else }}try(local.local_vars.api_gateway.rest_vpc_link_arn, local.local_vars.rest_vpc_link_arn, {{ .DefaultValue }}){{ end }}
  {{- else if eq .Name "apigw_domains" }}
  apigw_domains = try(local.local_vars.api_gateway.domains, local.local_vars.apigw_domains, [])
  {{- else if eq .Name "security_policy" }}
  security_policy = try(local.local_vars.security_policy, null)
  {{- else if eq .Name "http_vpc_link" }}
  http_vpc_link = try(local.local_vars.api_gateway.http_vpc_link, local.local_vars.http_vpc_link, {{ .DefaultValue }})
  {{- else if and $.vpc_link_v2_enabled (eq .Name "vpc_links_v2") }}
  vpc_links_v2 = merge(local.vpc_links_v2, {
    {{ $.vpc_linksv2_name | replace "${" "$${" | replace "%{" "%%{" | toJson }} = local.dependency_vpc_link == null ? null : merge(local.dependency_vpc_link, {
      vpc_id     = dependency.vpc.outputs.vpc_id
      subnet_ids = dependency.vpc.outputs.{{ $.vpc_linkv2_subnet_type }}_subnets
    })
  })
  {{- else if eq .Name "vpc_links_v2" "portal_products" "portal_organization" }}
  {{ .Name }} = try(local.local_vars.api_gateway.{{ .Name }}, local.local_vars.{{ .Name }}, {})
  {{- else }}
  {{ .Name }} = try(local.local_vars.{{ .Name }}, {{ .DefaultValue }})
  {{- end }}
  {{- end }}
  {{- end }}
  cross_account_acm = local.cross_account
  extra_tags = local.tags
}
