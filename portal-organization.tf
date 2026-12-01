##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

locals {
  portal_org_discovery = var.portal_organization.discovery
  portal_org_include   = try(local.portal_org_discovery.include, null)
  portal_org_exclude   = try(local.portal_org_discovery.exclude, null)
}

resource "aws_organizations_delegated_administrator" "portal" {
  for_each = var.portal_organization.delegated_administrator_account_ids

  account_id        = each.key
  service_principal = "apiportal.amazonaws.com"
}

resource "aws_ram_sharing_with_organization" "portal" {
  count = var.portal_organization.enable_ram_sharing ? 1 : 0
}

# The generic resource preserves explicit removal of features and the previous filter arm during a mode change.
# AWSCC 1.111.0 retains omitted filters from state and can plan both filter modes.
# The JSON document lets Cloud Control remove the previous scope in the same update.
resource "aws_cloudcontrolapi_resource" "portal_organization_discovery" {
  count = local.portal_org_discovery == null ? 0 : 1

  type_name = "AWS::APIPortal::OrganizationDiscoveryConfiguration"
  desired_state = jsonencode(merge(
    { DiscoverySources = local.portal_org_discovery.sources },
    length(local.portal_org_discovery.features) == 0 ? {} : { DiscoveryFeatures = local.portal_org_discovery.features },
    local.portal_org_include == null ? {} : {
      DiscoveryFilters = {
        InclusionFilters = {
          OrganizationalUnitIds = local.portal_org_include.organizational_unit_ids
          AccountIds            = local.portal_org_include.account_ids
        }
      }
    },
    local.portal_org_exclude == null ? {} : {
      DiscoveryFilters = {
        ExclusionFilters = {
          OrganizationalUnitIds = local.portal_org_exclude.organizational_unit_ids
          AccountIds            = local.portal_org_exclude.account_ids
          ResourceArns          = local.portal_org_exclude.resource_arns
        }
      }
    }
  ))

  lifecycle {
    precondition {
      condition     = !try(contains(local.portal_org_discovery.sources, "CLOUDFRONT"), false) || data.aws_region.current.region == "us-east-1"
      error_message = "API Portal CloudFront discovery requires the us-east-1 AWS Region."
    }
  }
}

resource "awscc_apiportal_discovery_enablement" "portal_organization_discovery_enablement" {
  count = try(local.portal_org_discovery.manage_enablement, false) ? 1 : 0

  discovery_enablement_id = aws_cloudcontrolapi_resource.portal_organization_discovery[0].id
}
