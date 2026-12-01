mock_provider "aws" {
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
}

mock_provider "aws" {
  alias = "cross_account"
}

mock_provider "awscc" {}

override_module {
  target = module.certificates
}

override_resource {
  target = aws_cloudcontrolapi_resource.portal_organization_discovery
  values = { id = "arn:aws:apiportal:us-east-1:123456789012:orgdiscoveryconfiguration" }
}

variables {
  org = {
    organization_name = "example"
    organization_unit = "platform"
    environment_type  = "test"
    environment_name  = "test"
  }
  domain_zone             = "example.com"
  cloudwatch_role_enabled = false
}

run "organization_settings_are_opt_in" {
  command = plan

  assert {
    condition = (
      length(aws_organizations_delegated_administrator.portal) == 0 &&
      length(aws_ram_sharing_with_organization.portal) == 0 &&
      length(aws_cloudcontrolapi_resource.portal_organization_discovery) == 0 &&
      length(awscc_apiportal_discovery_enablement.portal_organization_discovery_enablement) == 0 &&
      output.portal_organization_discovery_arn == null
    )
    error_message = "API Portal organization settings must be unmanaged by default."
  }
}

run "organization_onboarding_can_be_managed_separately" {
  command = plan

  variables {
    portal_organization = {
      delegated_administrator_account_ids = ["123456789012", "210987654321"]
      enable_ram_sharing                  = true
    }
  }

  assert {
    condition = (
      toset(keys(aws_organizations_delegated_administrator.portal)) == toset(var.portal_organization.delegated_administrator_account_ids) &&
      alltrue([for id, admin in aws_organizations_delegated_administrator.portal : admin.account_id == id && admin.service_principal == "apiportal.amazonaws.com"]) &&
      length(aws_ram_sharing_with_organization.portal) == 1 &&
      length(aws_cloudcontrolapi_resource.portal_organization_discovery) == 0 &&
      length(awscc_apiportal_discovery_enablement.portal_organization_discovery_enablement) == 0
    )
    error_message = "The management stack can manage delegation and RAM sharing independently of regional discovery."
  }
}

run "discovery_configuration_has_no_separate_enablement_by_default" {
  command = plan

  variables {
    extra_tags = { CostCenter = "platform" }
    portal_organization = {
      discovery = {
        sources  = ["API_GATEWAY", "CLOUDFRONT", "ELB"]
        features = ["AI_DISCOVERY"]
        include = {
          account_ids             = ["123456789012"]
          organizational_unit_ids = ["ou-abcd-12345678"]
        }
      }
    }
  }

  assert {
    condition = (
      length(aws_cloudcontrolapi_resource.portal_organization_discovery) == 1 &&
      aws_cloudcontrolapi_resource.portal_organization_discovery[0].type_name == "AWS::APIPortal::OrganizationDiscoveryConfiguration" &&
      aws_cloudcontrolapi_resource.portal_organization_discovery[0].desired_state == jsonencode({
        DiscoverySources  = ["API_GATEWAY", "CLOUDFRONT", "ELB"]
        DiscoveryFeatures = ["AI_DISCOVERY"]
        DiscoveryFilters = {
          InclusionFilters = {
            AccountIds            = ["123456789012"]
            OrganizationalUnitIds = ["ou-abcd-12345678"]
          }
        }
      }) &&
      length(awscc_apiportal_discovery_enablement.portal_organization_discovery_enablement) == 0 &&
      length(aws_organizations_delegated_administrator.portal) == 0 &&
      length(aws_ram_sharing_with_organization.portal) == 0
    )
    error_message = "The regional stack can configure inclusion filters without tagging, managing discovery start and stop or managing global settings."
  }
}

run "discovery_can_be_enabled_with_exclusion_filters" {
  command = plan

  variables {
    portal_organization = {
      discovery = {
        sources           = ["API_GATEWAY"]
        manage_enablement = true
        exclude = {
          account_ids             = ["210987654321"]
          organizational_unit_ids = ["ou-abcd-87654321"]
          resource_arns = [
            "arn:aws:cloudfront::123456789012:distribution/EXAMPLE123456",
            "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/internal/0123456789abcdef",
          ]
        }
      }
    }
  }

  assert {
    condition = aws_cloudcontrolapi_resource.portal_organization_discovery[0].desired_state == jsonencode({
      DiscoverySources = ["API_GATEWAY"]
      DiscoveryFilters = {
        ExclusionFilters = {
          AccountIds            = ["210987654321"]
          OrganizationalUnitIds = ["ou-abcd-87654321"]
          ResourceArns = [
            "arn:aws:cloudfront::123456789012:distribution/EXAMPLE123456",
            "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/internal/0123456789abcdef",
          ]
        }
      }
    })
    error_message = "The exclusion filter must carry the configured accounts, OUs and source resource ARNs."
  }

  assert {
    condition = (
      awscc_apiportal_discovery_enablement.portal_organization_discovery_enablement[0].discovery_enablement_id == output.portal_organization_discovery_arn &&
      output.portal_organization_discovery_arn == "arn:aws:apiportal:us-east-1:123456789012:orgdiscoveryconfiguration"
    )
    error_message = "Discovery enablement must reference the regional organization discovery configuration ARN."
  }
}

run "discovery_without_filters" {
  command = plan

  variables {
    portal_organization = {
      discovery = { sources = ["ELB"] }
    }
  }

  assert {
    condition     = aws_cloudcontrolapi_resource.portal_organization_discovery[0].desired_state == jsonencode({ DiscoverySources = ["ELB"] })
    error_message = "Omitted discovery features and filters should be absent from the request."
  }
}

run "filter_modes_are_mutually_exclusive" {
  command = plan

  variables {
    portal_organization = {
      discovery = {
        sources = ["API_GATEWAY"]
        include = { account_ids = ["123456789012"] }
        exclude = { account_ids = ["210987654321"] }
      }
    }
  }

  expect_failures = [var.portal_organization]
}

run "discovery_with_account_only_filter" {
  command = plan

  variables {
    portal_organization = {
      discovery = {
        sources = ["ELB"]
        include = { account_ids = ["123456789012"] }
      }
    }
  }

  assert {
    condition = aws_cloudcontrolapi_resource.portal_organization_discovery[0].desired_state == jsonencode({
      DiscoverySources = ["ELB"]
      DiscoveryFilters = {
        InclusionFilters = {
          AccountIds            = ["123456789012"]
          OrganizationalUnitIds = []
        }
      }
    })
    error_message = "Omitting the organizational unit filter must preserve account-only discovery."
  }
}

run "invalid_sources_rejected" {
  command = plan

  variables {
    portal_organization = {
      discovery = { sources = ["API_GATEWAY", "LAMBDA"] }
    }
  }

  expect_failures = [var.portal_organization]
}

run "missing_source_values_rejected" {
  command = plan

  variables {
    portal_organization = {
      discovery = { sources = null }
    }
  }

  expect_failures = [var.portal_organization]
}

run "invalid_features_rejected" {
  command = plan

  variables {
    portal_organization = {
      discovery = { sources = ["API_GATEWAY"], features = ["UNKNOWN"] }
    }
  }

  expect_failures = [var.portal_organization]
}

run "invalid_account_ids_rejected" {
  command = plan

  variables {
    portal_organization = {
      delegated_administrator_account_ids = ["123"]
    }
  }

  expect_failures = [var.portal_organization]
}

run "invalid_filter_ids_rejected" {
  command = plan

  variables {
    portal_organization = {
      discovery = {
        sources = ["API_GATEWAY"]
        include = { account_ids = ["123"], organizational_unit_ids = ["r-abcd"] }
      }
    }
  }

  expect_failures = [var.portal_organization]
}

run "invalid_exclusion_arns_rejected" {
  command = plan

  variables {
    portal_organization = {
      discovery = {
        sources = ["API_GATEWAY"]
        exclude = { resource_arns = ["arn:aws:apigateway:us-east-1::/restapis/a1b2c3d4e5"] }
      }
    }
  }

  expect_failures = [var.portal_organization]
}

run "cloudfront_discovery_requires_us_east_1" {
  command = plan

  override_data {
    target = data.aws_region.current
    values = { region = "eu-west-1" }
  }

  variables {
    portal_organization = {
      discovery = { sources = ["CLOUDFRONT"] }
    }
  }

  expect_failures = [aws_cloudcontrolapi_resource.portal_organization_discovery]
}
