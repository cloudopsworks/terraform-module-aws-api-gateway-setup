mock_provider "aws" {
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }

  mock_resource "aws_ram_resource_share" {
    defaults = {
      arn = "arn:aws:ram:us-east-1:123456789012:resource-share/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
    }
  }
}

mock_provider "aws" {
  alias = "cross_account"
}

mock_provider "awscc" {
  mock_resource "awscc_apiportal_product" {
    defaults = {
      id          = "arn:aws:apiportal:us-east-1:123456789012:products/a1b2c3d4e5"
      product_id  = "a1b2c3d4e5"
      product_arn = "arn:aws:apiportal:us-east-1:123456789012:products/a1b2c3d4e5"
    }
  }
}

override_module {
  target = module.certificates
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

run "products_are_opt_in" {
  command = plan

  assert {
    condition = (
      length(awscc_apiportal_product.portal_product) == 0 &&
      length(awscc_apiportal_product_managed_api_association.portal_product_membership) == 0 &&
      length(aws_ram_resource_share.portal_product) == 0 &&
      length(aws_ram_resource_association.portal_product) == 0 &&
      length(aws_ram_principal_association.portal_product) == 0 &&
      length(output.portal_products) == 0
    )
    error_message = "No API Portal products or shares should be created by default."
  }
}

run "products_with_optional_membership_and_sharing" {
  command = plan

  variables {
    extra_tags = { CostCenter = "platform" }
    portal_products = {
      billing = { display_name = "Billing APIs" }
      orders = {
        display_name = "Orders APIs"
        description  = "Order management endpoints"
        membership   = { managed_api_ids = ["k9l8m7n6o5", "a1b2c3d4e5"] }
        ram_share = {
          principals = {
            central = "234567890123"
            teams   = "arn:aws:organizations::123456789012:ou/o-1234567890/ou-abcd-efghijkl"
          }
        }
      }
    }
  }

  assert {
    condition = (
      keys(awscc_apiportal_product.portal_product) == keys(var.portal_products) &&
      awscc_apiportal_product.portal_product["billing"].display_name == "Billing APIs" &&
      awscc_apiportal_product.portal_product["orders"].display_name == "Orders APIs" &&
      awscc_apiportal_product.portal_product["orders"].description == "Order management endpoints" &&
      awscc_apiportal_product.portal_product["orders"].api_selection_configuration.api_selection_mode == "CUSTOM" &&
      {
        for tag in awscc_apiportal_product.portal_product["orders"].tags : tag.key => tag.value
      }["CostCenter"] == "platform"
    )
    error_message = "Products must use the modern API Portal product type and CUSTOM membership, with configured metadata."
  }

  assert {
    condition = (
      length(awscc_apiportal_product_managed_api_association.portal_product_membership) == 1 &&
      awscc_apiportal_product_managed_api_association.portal_product_membership["orders"].product_id == "a1b2c3d4e5" &&
      awscc_apiportal_product_managed_api_association.portal_product_membership["orders"].managed_api_ids == toset(["k9l8m7n6o5", "a1b2c3d4e5"])
    )
    error_message = "Only the configured membership should manage the complete set of promoted API IDs."
  }

  assert {
    condition = (
      length(aws_ram_resource_share.portal_product) == 1 &&
      length(aws_ram_resource_association.portal_product) == 1 &&
      length(aws_ram_principal_association.portal_product) == 2 &&
      aws_ram_resource_share.portal_product["orders"].name == "orders" &&
      !aws_ram_resource_share.portal_product["orders"].allow_external_principals &&
      aws_ram_resource_association.portal_product["orders"].resource_arn == "arn:aws:apiportal:us-east-1:123456789012:products/a1b2c3d4e5" &&
      aws_ram_principal_association.portal_product[jsonencode(["orders", "central"])].principal == "234567890123" &&
      aws_ram_principal_association.portal_product[jsonencode(["orders", "teams"])].principal == "arn:aws:organizations::123456789012:ou/o-1234567890/ou-abcd-efghijkl" &&
      aws_ram_principal_association.portal_product[jsonencode(["orders", "central"])].resource_share_arn == aws_ram_resource_share.portal_product["orders"].arn
    )
    error_message = "Only the configured product should be shared with the account and OU, with external principals disabled."
  }

  assert {
    condition = (
      output.portal_products["orders"].id == "a1b2c3d4e5" &&
      output.portal_products["orders"].arn == "arn:aws:apiportal:us-east-1:123456789012:products/a1b2c3d4e5" &&
      output.portal_products["orders"].ram_share_arn == "arn:aws:ram:us-east-1:123456789012:resource-share/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee" &&
      output.portal_products["billing"].id == "a1b2c3d4e5" &&
      output.portal_products["billing"].arn == "arn:aws:apiportal:us-east-1:123456789012:products/a1b2c3d4e5" &&
      output.portal_products["billing"].ram_share_arn == null
    )
    error_message = "The output must expose each product's own ID and ARN, with a share ARN only for the shared product."
  }
}

run "allow_external_sharing_explicitly" {
  command = plan

  variables {
    portal_products = {
      partner = {
        display_name = "Partner APIs"
        ram_share = {
          name                      = "partner-portal"
          allow_external_principals = true
          principals                = { partner = "234567890123" }
        }
      }
    }
  }

  assert {
    condition = (
      aws_ram_resource_share.portal_product["partner"].name == "partner-portal" &&
      aws_ram_resource_share.portal_product["partner"].allow_external_principals
    )
    error_message = "An explicitly authorized external share must use the name and external principal setting supplied by the caller."
  }
}

run "reject_blank_product_name" {
  command = plan

  variables {
    portal_products = { orders = { display_name = " " } }
  }

  expect_failures = [var.portal_products]
}

run "reject_null_product" {
  command = plan

  variables {
    portal_products = { orders = null }
  }

  expect_failures = [var.portal_products]
}

run "reject_empty_managed_api_membership" {
  command = plan

  variables {
    portal_products = {
      orders = {
        display_name = "Orders APIs"
        membership   = { managed_api_ids = [] }
      }
    }
  }

  expect_failures = [var.portal_products]
}

run "reject_iam_principal" {
  command = plan

  variables {
    portal_products = {
      orders = {
        display_name = "Orders APIs"
        ram_share = {
          principals = { operator = "arn:aws:iam::123456789012:role/operator" }
        }
      }
    }
  }

  expect_failures = [var.portal_products]
}

run "reject_duplicate_ram_principals" {
  command = plan

  variables {
    portal_products = {
      orders = {
        display_name = "Orders APIs"
        ram_share = {
          principals = { central = "234567890123", portal = "234567890123" }
        }
      }
    }
  }

  expect_failures = [var.portal_products]
}

run "reject_null_ram_principals" {
  command = plan

  variables {
    portal_products = {
      orders = {
        display_name = "Orders APIs"
        ram_share    = { principals = null }
      }
    }
  }

  expect_failures = [var.portal_products]
}
