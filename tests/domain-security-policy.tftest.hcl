mock_provider "aws" {
  mock_data "aws_region" {
    defaults = { id = "us-west-2", region = "us-west-2", name = "us-west-2" }
  }
}

mock_provider "aws" {
  alias = "cross_account"
}

mock_provider "awscc" {}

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
  acm_certificate_arn     = "arn:aws:acm:us-west-2:111122223333:certificate/11111111-1111-1111-1111-111111111111"
  cloudwatch_role_enabled = false
}

run "rest_tls_policy_defaults_follow_each_endpoint_type" {
  command = plan

  variables {
    apigw_domains = [
      { domain_name = "regional" },
      {
        domain_name         = "edge"
        endpoint_type       = "EDGE"
        acm_certificate_arn = "arn:aws:acm:us-east-1:111122223333:certificate/22222222-2222-2222-2222-222222222222"
      },
      { domain_name = "private", endpoint_type = "PRIVATE" },
    ]
  }

  assert {
    condition = (
      aws_api_gateway_domain_name.this["regional"].security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" &&
      aws_api_gateway_domain_name.this["edge"].security_policy == "SecurityPolicy_TLS12_PFS_2025_EDGE"
    )
    error_message = "Public REST custom domains must select the APIGateway.11 policy for their own endpoint type."
  }

  assert {
    condition = (
      aws_api_gateway_domain_name.this["regional"].endpoint_access_mode == "BASIC" &&
      aws_api_gateway_domain_name.this["edge"].endpoint_access_mode == "BASIC"
    )
    error_message = "Enhanced REST policies must default to BASIC endpoint access mode."
  }

  assert {
    condition = (
      aws_api_gateway_domain_name.this["private"].security_policy == "SecurityPolicy_TLS13_1_2_PFS_PQ_2025_09" &&
      aws_api_gateway_domain_name.this["private"].endpoint_access_mode == "BASIC"
    )
    error_message = "Private REST custom domains must default to an enhanced policy supporting TLS 1.2 and 1.3 with BASIC endpoint access mode."
  }

  assert {
    condition = (
      aws_api_gateway_domain_name.this["regional"].regional_certificate_arn == var.acm_certificate_arn &&
      aws_api_gateway_domain_name.this["regional"].certificate_arn == null &&
      aws_api_gateway_domain_name.this["edge"].certificate_arn == var.apigw_domains[1].acm_certificate_arn &&
      aws_api_gateway_domain_name.this["edge"].regional_certificate_arn == null
    )
    error_message = "The endpoint override must select the edge certificate field and preserve the regional domain's shared certificate."
  }
}

run "http_tls_policy_default_supports_mutual_tls" {
  command = plan

  variables {
    apigw_domains = [{
      domain_name = "http"
      version     = 2
      mutual_tls = {
        truststore_uri     = "s3://example-bucket/truststore.pem"
        truststore_version = "test-version"
      }
    }]
  }

  assert {
    condition     = one(aws_apigatewayv2_domain_name.this["http"].domain_name_configuration).security_policy == "TLS_1_2"
    error_message = "HTTP custom domains must default to the API Gateway V2 TLS_1_2 policy."
  }

  assert {
    condition = (
      one(aws_apigatewayv2_domain_name.this["http"].mutual_tls_authentication).truststore_uri == "s3://example-bucket/truststore.pem" &&
      one(aws_apigatewayv2_domain_name.this["http"].mutual_tls_authentication).truststore_version == "test-version"
    )
    error_message = "The default HTTP security policy must preserve the configured mutual TLS truststore."
  }
}

run "explicit_shared_policy_and_domain_override" {
  command = plan

  variables {
    security_policy = "TLS_1_2"
    apigw_domains = [
      { domain_name = "shared" },
      {
        domain_name          = "strict"
        security_policy      = "SecurityPolicy_TLS13_1_3_2025_09"
        endpoint_access_mode = "STRICT"
      },
    ]
  }

  assert {
    condition = (
      aws_api_gateway_domain_name.this["shared"].security_policy == "TLS_1_2" &&
      aws_api_gateway_domain_name.this["shared"].endpoint_access_mode == null
    )
    error_message = "An explicit shared legacy policy must take precedence over the endpoint default and leave the access mode unset."
  }

  assert {
    condition = (
      aws_api_gateway_domain_name.this["strict"].security_policy == "SecurityPolicy_TLS13_1_3_2025_09" &&
      aws_api_gateway_domain_name.this["strict"].endpoint_access_mode == "STRICT"
    )
    error_message = "Per-domain policy and access mode overrides must take precedence over shared defaults."
  }
}

run "shared_enhanced_policy_applies_only_to_rest_domains" {
  command = plan

  variables {
    security_policy = "SecurityPolicy_TLS13_1_3_2025_09"
    apigw_domains = [
      { domain_name = "rest" },
      {
        domain_name = "http-mtls"
        version     = 2
        mutual_tls = {
          truststore_uri = "s3://example-bucket/truststore.pem"
        }
      },
      {
        domain_name     = "http"
        version         = 2
        security_policy = "TLS_1_2"
      },
    ]
  }

  assert {
    condition = (
      aws_api_gateway_domain_name.this["rest"].security_policy == "SecurityPolicy_TLS13_1_3_2025_09" &&
      aws_api_gateway_domain_name.this["rest"].endpoint_access_mode == "BASIC"
    )
    error_message = "The REST domain must inherit the shared enhanced security policy."
  }

  assert {
    condition = (
      one(aws_apigatewayv2_domain_name.this["http"].domain_name_configuration).security_policy == "TLS_1_2" &&
      one(aws_apigatewayv2_domain_name.this["http-mtls"].domain_name_configuration).security_policy == "TLS_1_2" &&
      one(aws_apigatewayv2_domain_name.this["http-mtls"].mutual_tls_authentication).truststore_uri == "s3://example-bucket/truststore.pem"
    )
    error_message = "HTTP domains must use TLS_1_2 with or without an explicit policy and preserve the configured mutual TLS truststore."
  }
}

run "endpoint_access_mode_requires_enhanced_rest_policy" {
  command = plan

  variables {
    security_policy = "TLS_1_2"
    apigw_domains = [{
      domain_name          = "legacy"
      endpoint_access_mode = "STRICT"
    }]
  }

  expect_failures = [aws_api_gateway_domain_name.this["legacy"]]
}

run "http_domain_rejects_endpoint_access_mode" {
  command = plan

  variables {
    apigw_domains = [{
      domain_name          = "http"
      version              = 2
      endpoint_access_mode = "BASIC"
    }]
  }

  expect_failures = [var.apigw_domains]
}

run "http_domain_rejects_unsupported_policy" {
  command = plan

  variables {
    apigw_domains = [{
      domain_name     = "http"
      version         = 2
      security_policy = "SecurityPolicy_TLS13_1_3_2025_09"
    }]
  }

  expect_failures = [var.apigw_domains]
}
