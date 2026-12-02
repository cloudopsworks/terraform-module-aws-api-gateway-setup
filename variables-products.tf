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
##   API Portal products and AWS RAM sharing
#   Pass IDs of APIs already promoted to API Portal. A membership entry manages the
#   complete set of APIs associated with its product. The portal owner adds products
#   to the externally provisioned portal.
#
#   portal_products: # (Optional) AWS API Portal products by stable key. Default: {}
#     orders: # (Required) Example product key. Use a nonblank key and keep it stable.
#       display_name: "Orders APIs" # (Required) Product display name, up to 255 characters.
#       description: "Order management endpoints" # (Optional) Description, up to 1024 characters. Default: null
#       membership: # (Optional) Manage the complete set of associated APIs. Default: null
#         managed_api_ids: # (Required) Nonempty set of managed API IDs, each 10 to 30 lowercase alphanumeric characters.
#           - "a1b2c3d4e5"
#       ram_share: # (Optional) Share this product via AWS RAM. Default: null
#         name: "orders-api-product" # (Optional) RAM resource share name. Default: product key
#         principals: # (Required) Nonempty map of stable keys to unique AWS account IDs, organization ARNs, or OU ARNs.
#           portal_account: "123456789012" # (Required) Example principal key and its 12-digit AWS account ID.
#         allow_external_principals: false # (Optional) Allow principals outside the organization. Default: false
#
## Top-level input
#
# portal_products: {} # (Optional) Same product map as api_gateway.portal_products. Default: {}
variable "portal_products" {
  description = "(Optional) AWS API Portal products with managed API membership and RAM sharing, keyed by a stable name. Default: {}"
  type = map(object({
    display_name = string
    description  = optional(string)
    membership = optional(object({
      managed_api_ids = set(string)
    }))
    ram_share = optional(object({
      name                      = optional(string)
      principals                = map(string)
      allow_external_principals = optional(bool, false)
    }))
  }))
  default  = {}
  nullable = false

  validation {
    condition = alltrue([
      for key, product in var.portal_products : try(
        trimspace(key) != "" && trimspace(product.display_name) != "" &&
        length(product.display_name) <= 255 &&
        (product.description == null ? true : length(product.description) <= 1024),
        false
      )
    ])
    error_message = "Each portal product must have a nonblank key and display_name (up to 255 characters), and an optional description up to 1024 characters."
  }

  validation {
    condition = alltrue([
      for product in values(var.portal_products) : try(product.membership, null) == null ? true : try(
        length(product.membership.managed_api_ids) > 0 &&
        alltrue([for id in product.membership.managed_api_ids : can(regex("^[a-z0-9]{10,30}$", id))]),
        false
      )
    ])
    error_message = "When membership is supplied, managed_api_ids must contain at least one API Portal managed API ID (10 to 30 lowercase alphanumeric characters)."
  }

  validation {
    condition = alltrue([
      for product in values(var.portal_products) : try(product.ram_share, null) == null ? true : try(
        (product.ram_share.name == null ? true : trimspace(product.ram_share.name) != "") &&
        length(product.ram_share.principals) > 0 &&
        length(distinct(values(product.ram_share.principals))) == length(product.ram_share.principals) &&
        alltrue([
          for key, principal in product.ram_share.principals : trimspace(key) != "" &&
          can(regex("^([0-9]{12}|arn:[^:]+:organizations::[0-9]{12}:(organization/o-[a-z0-9]+|ou/o-[a-z0-9]+/ou-[a-z0-9-]+))$", principal))
        ]),
        false
      )
    ])
    error_message = "A RAM share must have a nonblank optional name and at least one unique principal with a nonblank key. Use AWS account IDs, organization ARNs, or organizational unit ARNs."
  }
}
