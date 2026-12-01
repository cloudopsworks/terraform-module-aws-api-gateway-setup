##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

# api_gateway: # (Optional) Preferred Terragrunt layout for API Gateway settings.
#
##   API Portal organization settings
#   Configure delegated administrators and RAM sharing from the Organizations management
#   account. Discovery is regional. For scope filters, uncomment either the include
#   example or the exclude example.
#
#   portal_organization: # (Optional) Organization-wide API Portal settings. Default: {}
#     delegated_administrator_account_ids: # (Optional) Set of 12-digit member account IDs to register as delegated API Portal administrators. Default: []
#       - "123456789012"
#     enable_ram_sharing: true # (Optional) Enable and manage organization-wide RAM sharing. Default: false
#     discovery: # (Optional) Regional organization discovery configuration. Default: null
#       sources: # (Required) Nonempty set containing "API_GATEWAY", "ELB", or "CLOUDFRONT". CloudFront requires us-east-1.
#         - "API_GATEWAY"
#       features: # (Optional) Set of discovery features. Valid value is "AI_DISCOVERY". Default: []
#         - "AI_DISCOVERY"
#       manage_enablement: true # (Optional) Manage the separate resource that starts and stops discovery. Configuring discovery sources can also start discovery. Default: false
#       include: # (Optional) Include only matching accounts or OUs. Choose include or exclude. Default: null
#         organizational_unit_ids: # (Optional) Set of up to 50 OU IDs to include, in the form "ou-abcd-12345678". Default: []
#           - "ou-abcd-12345678"
#         account_ids: # (Optional) Set of up to 50 12-digit AWS account IDs to include. Default: []
#           - "123456789012"
#       exclude: # (Optional) Exclude matching accounts, OUs or resources. Choose include or exclude. Default: null
#         organizational_unit_ids: # (Optional) Set of up to 50 OU IDs to exclude, in the form "ou-abcd-12345678". Default: []
#           - "ou-abcd-87654321"
#         account_ids: # (Optional) Set of up to 50 12-digit AWS account IDs to exclude. Default: []
#           - "210987654321"
#         resource_arns: # (Optional) Set of up to 50 ELB or CloudFront resource ARNs to exclude, each 20 to 2048 characters. Default: []
#           - "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/internal/0123456789abcdef"
#
## Top-level input
#
# portal_organization: {} # (Optional) Same organization settings as api_gateway.portal_organization. Default: {}
variable "portal_organization" {
  description = "(Optional) AWS API Portal organization settings for delegated administrators, RAM sharing and regional discovery. Default: {}"
  type = object({
    delegated_administrator_account_ids = optional(set(string), [])
    enable_ram_sharing                  = optional(bool, false)
    discovery = optional(object({
      sources           = set(string)
      features          = optional(set(string), [])
      manage_enablement = optional(bool, false)
      include = optional(object({
        organizational_unit_ids = optional(set(string), [])
        account_ids             = optional(set(string), [])
      }))
      exclude = optional(object({
        organizational_unit_ids = optional(set(string), [])
        account_ids             = optional(set(string), [])
        resource_arns           = optional(set(string), [])
      }))
    }))
  })
  default  = {}
  nullable = false

  validation {
    condition = alltrue([
      for id in var.portal_organization.delegated_administrator_account_ids :
      can(regex("^[0-9]{12}$", id))
    ])
    error_message = "API Portal delegated administrator account IDs must be 12 digits."
  }

  validation {
    condition = var.portal_organization.discovery == null ? true : try(
      length(var.portal_organization.discovery.sources) > 0 &&
      length(setsubtract(var.portal_organization.discovery.sources, ["API_GATEWAY", "ELB", "CLOUDFRONT"])) == 0 &&
      length(setsubtract(var.portal_organization.discovery.features, ["AI_DISCOVERY"])) == 0,
      false
    )
    error_message = "API Portal discovery requires at least one source (API_GATEWAY, ELB or CLOUDFRONT) and supports only the AI_DISCOVERY feature."
  }

  validation {
    condition = var.portal_organization.discovery == null ? true : (
      var.portal_organization.discovery.include == null || var.portal_organization.discovery.exclude == null
    )
    error_message = "API Portal discovery can use either include or exclude filters."
  }

  validation {
    condition = var.portal_organization.discovery == null ? true : alltrue([
      for filter in [var.portal_organization.discovery.include, var.portal_organization.discovery.exclude] :
      filter == null ? true : (
        length(filter.organizational_unit_ids) <= 50 && length(filter.account_ids) <= 50 &&
        alltrue([for id in filter.organizational_unit_ids : can(regex("^ou-[a-z0-9]{4,32}-[a-z0-9]{8,32}$", id))]) &&
        alltrue([for id in filter.account_ids : can(regex("^[0-9]{12}$", id))])
      )
    ])
    error_message = "API Portal discovery filters allow up to 50 AWS account IDs of 12 digits and 50 organizational unit IDs of the form ou-abcd-12345678 per filter."
  }

  validation {
    condition = try(var.portal_organization.discovery.exclude, null) == null ? true : (
      length(var.portal_organization.discovery.exclude.resource_arns) <= 50 &&
      alltrue([
        for arn in var.portal_organization.discovery.exclude.resource_arns :
        can(regex("^arn:aws[a-z-]*:(elasticloadbalancing|cloudfront):[a-z0-9-]*:([0-9]{12})?:.+$", arn)) &&
        try(length(arn) >= 20 && length(arn) <= 2048, false)
      ])
    )
    error_message = "API Portal discovery permits up to 50 Elastic Load Balancing or CloudFront resource ARNs in the exclusion filter."
  }
}
