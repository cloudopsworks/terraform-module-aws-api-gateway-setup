mock_provider "awscc" {}

mock_provider "aws" {
  mock_data "aws_region" {
    defaults = { region = "us-east-1", name = "us-east-1" }
  }

  mock_data "aws_vpc" {
    defaults = { cidr_block = "10.0.0.0/16" }
  }

  mock_resource "aws_security_group" {
    defaults = { id = "sg-0aaaaaaaaaaaaaaaa" }
  }

  mock_resource "aws_api_gateway_vpc_link" {
    defaults = { id = "v1mock" }
  }

}

mock_provider "aws" {
  alias = "cross_account"
}

override_resource {
  target = aws_apigatewayv2_vpc_link.vpc_link
  values = { id = "v2mock" }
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

  name_prefix             = "edge"
  domain_zone             = "example.com"
  cloudwatch_role_enabled = false
}

run "default_has_no_links" {
  command = plan

  assert {
    condition = (
      length(aws_apigatewayv2_vpc_link.named) == 0 &&
      length(output.apigw_vpc_links_v2) == 0 &&
      length(aws_api_gateway_vpc_link.vpc_link) == 0 &&
      length(aws_apigatewayv2_vpc_link.vpc_link) == 0
    )
    error_message = "The default configuration must not create VPC links."
  }

  assert {
    condition = (
      output.apigw_rest_vpc_link_name == null &&
      output.apigw_rest_vpc_link_id == null &&
      output.apigw_http_vpc_link_name == null &&
      output.apigw_http_vpc_link_id == null
    )
    error_message = "Disabled legacy link outputs must remain null."
  }
}

run "legacy_rest" {
  command = plan

  variables {
    rest_vpc_link_arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/net/legacy/0123456789abcdef"
  }

  assert {
    condition = (
      length(aws_api_gateway_vpc_link.vpc_link) == 1 &&
      aws_api_gateway_vpc_link.vpc_link[0].target_arns == tolist([var.rest_vpc_link_arn]) &&
      output.apigw_rest_vpc_link_name == "vpc-link-edge-${local.system_name}" &&
      output.apigw_rest_vpc_link_id == "v1mock" &&
      output.apigw_http_vpc_link_name == null &&
      output.apigw_http_vpc_link_id == null &&
      length(output.apigw_vpc_links_v2) == 0
    )
    error_message = "The legacy REST link and outputs must preserve the NLB configuration."
  }
}

run "legacy_http" {
  command = plan

  variables {
    http_vpc_link = {
      vpc_id             = "vpc-0123456789abcdef0"
      subnet_ids         = ["subnet-0123456789abcdef0"]
      security_group_ids = ["sg-0123456789abcdef0"]
    }
  }

  assert {
    condition = (
      length(aws_apigatewayv2_vpc_link.vpc_link) == 1 &&
      aws_apigatewayv2_vpc_link.vpc_link[0].subnet_ids == toset(var.http_vpc_link.subnet_ids) &&
      aws_apigatewayv2_vpc_link.vpc_link[0].security_group_ids == toset(["sg-0123456789abcdef0", "sg-0aaaaaaaaaaaaaaaa"]) &&
      aws_security_group.apigw_http[0].vpc_id == var.http_vpc_link.vpc_id &&
      output.apigw_http_vpc_link_name == "http-link-edge-${local.system_name}" &&
      output.apigw_http_vpc_link_id == "v2mock" &&
      output.apigw_rest_vpc_link_name == null &&
      output.apigw_rest_vpc_link_id == null &&
      length(output.apigw_vpc_links_v2) == 0
    )
    error_message = "The legacy HTTP link must retain both its managed group and its caller-supplied group."
  }
}

run "multiple_named_links" {
  command = plan

  variables {
    vpc_links_v2 = {
      orders = {
        subnet_ids         = ["subnet-01111111111111111", "subnet-02222222222222222"]
        security_group_ids = ["sg-01111111111111111"]
      }
      billing = {
        subnet_ids         = ["subnet-03333333333333333"]
        security_group_ids = ["sg-02222222222222222"]
      }
    }
  }

  assert {
    condition = (
      keys(aws_apigatewayv2_vpc_link.named) == keys(var.vpc_links_v2) &&
      keys(output.apigw_vpc_links_v2) == keys(var.vpc_links_v2) &&
      length(aws_security_group.apigw_http) == 0 &&
      length(aws_api_gateway_vpc_link.vpc_link) == 0 &&
      length(aws_apigatewayv2_vpc_link.vpc_link) == 0
    )
    error_message = "The named links must expose their own keys without creating legacy links or a managed group."
  }

  assert {
    condition = alltrue([
      for name, network in var.vpc_links_v2 :
      aws_apigatewayv2_vpc_link.named[name].subnet_ids == toset(network.subnet_ids) &&
      aws_apigatewayv2_vpc_link.named[name].security_group_ids == toset(network.security_group_ids) &&
      aws_apigatewayv2_vpc_link.named[name].tags["Name"] == name &&
      output.apigw_vpc_links_v2[name].name == name &&
      output.apigw_vpc_links_v2[name].id == aws_apigatewayv2_vpc_link.named[name].id
    ])
    error_message = "Each key must return its own link with the requested network and name."
  }
}

run "named_links_alongside_legacy_links" {
  command = plan

  variables {
    rest_vpc_link_arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/net/legacy/0123456789abcdef"
    http_vpc_link = {
      vpc_id     = "vpc-0123456789abcdef0"
      subnet_ids = ["subnet-0123456789abcdef0"]
    }
    vpc_links_v2 = {
      orders = {
        subnet_ids         = ["subnet-01111111111111111"]
        security_group_ids = ["sg-01111111111111111"]
      }
      billing = {
        subnet_ids         = ["subnet-02222222222222222"]
        security_group_ids = ["sg-02222222222222222"]
      }
    }
  }

  assert {
    condition = (
      keys(output.apigw_vpc_links_v2) == keys(var.vpc_links_v2) &&
      output.apigw_rest_vpc_link_id == "v1mock" &&
      output.apigw_http_vpc_link_id == "v2mock" &&
      aws_api_gateway_vpc_link.vpc_link[0].target_arns == tolist([var.rest_vpc_link_arn]) &&
      aws_apigatewayv2_vpc_link.vpc_link[0].security_group_ids == toset(["sg-0aaaaaaaaaaaaaaaa"])
    )
    error_message = "Named links must coexist with both existing counted link resources."
  }
}

run "reject_empty_subnets" {
  command = plan

  variables {
    vpc_links_v2 = { orders = { subnet_ids = [], security_group_ids = ["sg-01111111111111111"] } }
  }

  expect_failures = [var.vpc_links_v2]
}

run "reject_blank_group" {
  command = plan

  variables {
    vpc_links_v2 = { orders = { subnet_ids = ["subnet-01111111111111111"], security_group_ids = [" "] } }
  }

  expect_failures = [var.vpc_links_v2]
}

run "reject_null_groups" {
  command = plan

  variables {
    vpc_links_v2 = { orders = { subnet_ids = ["subnet-01111111111111111"], security_group_ids = null } }
  }

  expect_failures = [var.vpc_links_v2]
}

run "reject_blank_key" {
  command = plan

  variables {
    vpc_links_v2 = { " " = { subnet_ids = ["subnet-01111111111111111"], security_group_ids = ["sg-01111111111111111"] } }
  }

  expect_failures = [var.vpc_links_v2]
}

run "reject_null_link" {
  command = plan

  variables {
    vpc_links_v2 = { orders = null }
  }

  expect_failures = [var.vpc_links_v2]
}
