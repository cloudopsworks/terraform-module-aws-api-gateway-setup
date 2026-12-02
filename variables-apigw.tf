##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

# name_prefix: "edge" # (Optional) Prefix added to generated resource names. Default: ""
variable "name_prefix" {
  description = "(Optional) Prefix added to generated resource names. Default: \"\""
  type        = string
  default     = ""
}

# api_gateway: # (Optional) Preferred Terragrunt layout for API Gateway settings.
#
##   API Gateway custom domains
#   Use a certificate in the API Region for Regional and private domains or in us-east-1 for edge-optimized domains.
#   The mutual TLS fields below apply to version 2 domains. Use an ACM certificate that
#   needs no ownership verification certificate ARN, which this module cannot supply.
#
#   domains: # (Optional) API Gateway custom domains to create. Default: []
#     - domain_name: "api" # (Required) Host label. With the zone set to "example.com", the domain is "api.example.com".
#       version: 1 # (Optional) Custom domain type. Valid values are 1 (REST API) and 2 (HTTP API). Other values are ignored. Default: 1
#       acm_certificate_arn: "" # (Optional) Per-domain ACM certificate ARN. Falls back to the shared ARN, then the ACM helper. Default: ""
#       endpoint_type: "REGIONAL" # (Optional) "REGIONAL", "EDGE", or "PRIVATE" for REST, "REGIONAL" for HTTP. When empty, use endpoint_config_types (its first entry for HTTP). Default: ""
#       security_policy: "" # (Optional) REST policy override. HTTP accepts only "TLS_1_2". Default: inherit the REST policy or use the endpoint default.
#       endpoint_access_mode: "BASIC" # (Optional) Enhanced REST policies only. Use BASIC for migration or STRICT after validating traffic. Default: BASIC for enhanced policies, otherwise unset.
#       ip_address_type: "ipv4" # (Optional) HTTP domain address type. Valid values are "ipv4" and "dualstack". Default: "ipv4"
#       mutual_tls: # (Optional) Mutual TLS settings for HTTP domains. Default: {}
#         truststore_uri: "s3://example-bucket/truststore.pem" # (Required) S3 URI of the truststore when mutual TLS is enabled.
#         truststore_version: "example-object-version-id" # (Optional) S3 object version ID. Requires bucket versioning. Default: latest object
#
## Top-level input
#
# apigw_domains: [] # (Optional) Same domain list as api_gateway.domains. Default: []
variable "apigw_domains" {
  description = "(Optional) API Gateway custom domains to create. Default: []"
  type = list(object({
    domain_name          = string
    version              = optional(number, 1)
    acm_certificate_arn  = optional(string, "")
    endpoint_type        = optional(string, "")
    security_policy      = optional(string, "")
    endpoint_access_mode = optional(string)
    ip_address_type      = optional(string, "ipv4")
    mutual_tls           = optional(map(string), {})
  }))
  default = []

  validation {
    condition = alltrue([
      for domain in var.apigw_domains : domain.endpoint_access_mode == null ? true : (
        domain.version == 1 && contains(["BASIC", "STRICT"], domain.endpoint_access_mode)
      )
    ])
    error_message = "Set endpoint_access_mode only on REST domains (version 1) and use BASIC or STRICT."
  }

  validation {
    condition = alltrue([
      for domain in var.apigw_domains : domain.version != 2 || contains(["", "TLS_1_2"], domain.security_policy)
    ])
    error_message = "HTTP API custom domains (version 2) only support TLS_1_2. Omit the per-domain security_policy or set it to TLS_1_2."
  }
}

# api_gateway: # (Optional) Preferred Terragrunt layout for API Gateway settings.
#   zone: "example.com" # (Required) Base DNS zone appended to each custom domain.
#
## Top-level input
#
# domain_zone: "example.com" # (Required if api_gateway.zone is absent) Base DNS zone.
variable "domain_zone" {
  description = "(Required) Base DNS zone appended to each apigw_domains entry."
  type        = string
}

# acm_certificate_arn: "" # (Optional) Shared ACM certificate ARN for domains without their own. When empty, the ACM helper creates a certificate. Default: ""
variable "acm_certificate_arn" {
  description = "(Optional) Shared ACM certificate ARN for API Gateway custom domains. Default: \"\""
  type        = string
  default     = ""
  nullable    = false
}

## Shared endpoint configuration
# A domain's endpoint_type takes precedence. Its effective endpoint type selects the
# REST certificate field and default TLS policy. HTTP domains require REGIONAL.
#
# endpoint_config_types: # (Optional) Default endpoint types. Use "REGIONAL", "EDGE", or "PRIVATE" for REST and "REGIONAL" for HTTP. Default: ["REGIONAL"]
#   - "REGIONAL"
variable "endpoint_config_types" {
  description = "(Optional) Default endpoint types for API Gateway custom domains. Default: [\"REGIONAL\"]"
  type        = list(string)
  default     = ["REGIONAL"]
  nullable    = false
}

## Shared TLS policy
# Regional and private REST default to SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09.
# Edge-optimized REST defaults to SecurityPolicy_TLS12_PFS_2025_EDGE.
# HTTP domains always use TLS_1_2, including in stacks with a shared REST policy.
#
# security_policy: "" # (Optional) Shared REST custom-domain TLS policy override. Default: select an enhanced policy by endpoint type.
variable "security_policy" {
  description = "(Optional) Shared REST custom-domain TLS policy override. An empty string selects an enhanced policy by endpoint type. HTTP domains always use TLS_1_2."
  type        = string
  default     = ""
  nullable    = false
}

# api_gateway: # (Optional) Preferred Terragrunt layout for API Gateway settings.
#   rest_vpc_link_arn: "" # (Optional) Network Load Balancer ARN used to create a REST VPC link V1. No link is created when empty. Default: ""
#
## Top-level input
#
# rest_vpc_link_arn: "" # (Optional) Same NLB ARN as api_gateway.rest_vpc_link_arn. Default: ""
variable "rest_vpc_link_arn" {
  description = "(Optional) Network Load Balancer ARN used to create a REST VPC link V1. Default: \"\""
  type        = string
  default     = ""
}

# api_gateway: # (Optional) Preferred Terragrunt layout for API Gateway settings.
#   http_vpc_link: # (Optional) Existing single-link configuration for HTTP APIs. No link is created when empty. Default: {}
#     vpc_id: "vpc-0123456789abcdef0" # (Required) VPC containing the link subnets and its generated security group.
#     subnet_ids: # (Required) List of subnet IDs for the link network interfaces.
#       - "subnet-0123456789abcdef0"
#     security_group_ids: # (Optional) List of additional security group IDs. The module always attaches its generated group. Default: []
#       - "sg-0123456789abcdef0"
#
## Top-level input
#
# http_vpc_link: {} # (Optional) Same single-link settings as api_gateway.http_vpc_link. Default: {}
variable "http_vpc_link" {
  description = "(Optional) Existing single-link configuration for HTTP APIs. Default: {}"
  type        = any
  default     = {}
}

# api_gateway: # (Optional) Preferred Terragrunt layout for API Gateway settings.
#
##   Named VPC links V2
#   Select the desired link ID in the API stack with apigw_vpc_links_v2["orders"].id.
#   API Gateway requires the API, the VPC link, and the private integration target
#   to be in the same AWS account.
#   With no group selections, each link gets its own group with no inbound rules
#   and outbound IPv4 TCP on ports 1 to 65535.
#
#   vpc_links_v2: # (Optional) Named VPC links V2 for REST and HTTP APIs. Default: {}
#     orders: # (Required) Link key used in the AWS name <key>-<system_name>. Use a nonempty key without surrounding whitespace.
#       subnet_ids: # (Required) Subnets in one VPC for the link interfaces. The VPC dependency supplies these for its selected link.
#         - "subnet-0123456789abcdef0"
#       vpc_id: "vpc-0123456789abcdef0" # (Optional) Expected VPC when resolving or creating groups. Default: inferred from a link subnet.
#       security_group_ids: # (Optional) Existing security group IDs in the same VPC. Default: []
#         - "sg-0123456789abcdef0"
#       security_groups: # (Optional) Exact EC2 security group names in the link VPC. Can be combined with IDs. Default: []
#         - "api-link"
#
##   VPC dependency shorthand
#   Prefer an entry in vpc_links_v2 using the selected link key. When that entry is
#   absent and the VPC dependency is enabled, the scaffold checks api_gateway.vpc_link_v2,
#   then the top-level vpc_link_v2. The dependency supplies vpc_id and subnet_ids.
#
#   vpc_link_v2: # (Optional) Group settings for the selected dependency-backed link. Default: {}
#     security_group_ids: # (Optional) Existing group IDs. Default: []
#       - "sg-0123456789abcdef0"
#     security_groups: # (Optional) Exact EC2 group names in the link VPC. Default: []
#       - "api-link"
#
## Top-level input
#
# vpc_links_v2: {} # (Optional) Same named links as api_gateway.vpc_links_v2. Default: {}
# vpc_link_v2: {} # (Optional) Top-level Terragrunt shorthand for the VPC dependency. Default: {}
variable "vpc_links_v2" {
  description = "(Optional) VPC links V2 for REST and HTTP APIs. Each AWS link name is the configured key followed by the full system name. Default: {}"
  type = map(object({
    subnet_ids         = set(string)
    vpc_id             = optional(string)
    security_group_ids = optional(set(string), [])
    security_groups    = optional(list(string), [])
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for name in keys(var.vpc_links_v2) : name != "" && name == trimspace(name)])
    error_message = "VPC link V2 keys must be nonempty and have no leading or trailing whitespace."
  }

  validation {
    condition = alltrue([
      for link in values(var.vpc_links_v2) : try(
        length(link.subnet_ids) > 0 &&
        alltrue([for id in setunion(link.subnet_ids, link.security_group_ids) : try(trimspace(id) != "", false)]) &&
        alltrue([for name in link.security_groups : try(trimspace(name) != "", false)]) &&
        (link.vpc_id == null ? true : trimspace(link.vpc_id) != ""),
        false
      )
    ])
    error_message = "Each VPC link V2 requires nonempty subnet_ids. Subnet IDs, security group IDs and names, and any supplied VPC ID must be nonblank."
  }
}

# cloudwatch_role_enabled: true # (Optional) Create the IAM role and API Gateway account setting for CloudWatch logging. Default: true
variable "cloudwatch_role_enabled" {
  description = "(Optional) Create the IAM role and API Gateway account setting for CloudWatch logging. Default: true"
  type        = bool
  default     = true
  nullable    = false
}

# cross_account_acm: false # (Optional) Validate the ACM certificate against the Route53 zone reached through the aws.cross_account provider. Default: false
#
## Cross-account certificate validation
# Terragrunt always generates provider.l.tf because the module requires the aws.cross_account alias.
#
# cross_account: # (Optional) Top-level Terragrunt settings for the ACM validation provider.
#   enabled: false # (Optional) Use the cross-account provider for Route 53 validation. Takes precedence over cross_account_acm. Default: false
#   alias: "cross_account" # (Optional) Provider alias emitted into provider.l.tf. Keep the module's required alias. Default: "cross_account"
#   region: "us-east-1" # (Optional) Provider Region. Defaults to global-inputs.yaml default.region.
#   sts_role_arn: "arn:aws:iam::123456789012:role/terraform-access-role" # (Optional) Role assumed for cross-account Route 53 validation. Defaults to global-inputs.yaml default.sts_role_arn.
variable "cross_account_acm" {
  description = "(Optional) Validate the ACM certificate through Route 53 using the aws.cross_account provider alias. Default: false"
  type        = bool
  default     = false
  nullable    = false
}

# alerts: # (Optional) Alert settings forwarded to the ACM helper module. Default: {}
#   enabled: false # (Optional) Alert enablement flag. Default: false
#   priority: 3 # (Optional) Numeric alert priority. Default: 3
#   sns_topic_arn: "" # (Optional) SNS topic ARN for alerts. Default: ""
variable "alerts" {
  description = "(Optional) Alert settings forwarded to the ACM certificate helper module. Default: {}"
  type = object({
    enabled       = optional(bool, false)
    priority      = optional(number, 3)
    sns_topic_arn = optional(string, "")
  })
  default  = {}
  nullable = false
}

# client_certificates: # (Optional) API Gateway client certificates keyed by identifier. Default: {}
#   partner-a: "Partner A client certificate" # (Required) Example certificate identifier and its string description.
variable "client_certificates" {
  description = "(Optional) API Gateway client certificate descriptions keyed by certificate identifier. Default: {}"
  type        = map(string)
  default     = {}
}

# api_keys: # (Optional) API Gateway API keys keyed by identifier. Default: {}
#   default: # (Required) Example API key identifier.
#     description: "Default API key" # (Required) API key description.
#     enabled: true # (Optional) Whether callers can use the key. Default: true
#     value: null # (Optional) Alphanumeric key value, 20 to 128 characters. AWS generates the value when omitted. Default: null
variable "api_keys" {
  description = "(Optional) API Gateway API key definitions keyed by identifier. Default: {}"
  type = map(object({
    description = string
    enabled     = optional(bool, true)
    value       = optional(string, null)
  }))
  default = {}
}
