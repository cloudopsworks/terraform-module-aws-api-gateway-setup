##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

locals {
  portal_product_shares = {
    for key, product in var.portal_products : key => product.ram_share
    if try(product.ram_share != null, false)
  }

  portal_product_share_principals = flatten([
    for product_key, share in local.portal_product_shares : [
      for key, principal in coalesce(share.principals, {}) : {
        key         = jsonencode([product_key, key])
        product_key = product_key
        principal   = principal
      }
    ]
  ])
}

resource "awscc_apiportal_product" "portal_product" {
  for_each = var.portal_products

  display_name                = each.value.display_name
  description                 = each.value.description
  api_selection_configuration = { api_selection_mode = "CUSTOM" }
  tags = [
    for key, value in local.all_tags : { key = key, value = value }
  ]
}

resource "awscc_apiportal_product_managed_api_association" "portal_product_membership" {
  for_each = {
    for key, product in var.portal_products : key => product.membership
    if try(product.membership != null, false)
  }

  product_id      = awscc_apiportal_product.portal_product[each.key].product_id
  managed_api_ids = each.value.managed_api_ids
}

resource "aws_ram_resource_share" "portal_product" {
  for_each = local.portal_product_shares

  name                      = coalesce(each.value.name, each.key)
  allow_external_principals = each.value.allow_external_principals
  tags                      = local.all_tags
}

resource "aws_ram_resource_association" "portal_product" {
  for_each = local.portal_product_shares

  resource_arn       = awscc_apiportal_product.portal_product[each.key].product_arn
  resource_share_arn = aws_ram_resource_share.portal_product[each.key].arn
}

resource "aws_ram_principal_association" "portal_product" {
  for_each = {
    for entry in local.portal_product_share_principals : entry.key => entry
  }

  principal          = each.value.principal
  resource_share_arn = aws_ram_resource_association.portal_product[each.value.product_key].resource_share_arn

  depends_on = [aws_ram_sharing_with_organization.portal]
}
