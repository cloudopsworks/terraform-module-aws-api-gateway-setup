## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.3 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.35 |
| <a name="requirement_awscc"></a> [awscc](#requirement\_awscc) | ~> 1.111 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | ~> 6.35 |
| <a name="provider_awscc"></a> [awscc](#provider\_awscc) | ~> 1.111 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_certificates"></a> [certificates](#module\_certificates) | git::https://github.com/cloudopsworks/terraform-module-aws-acm-certificate.git | v1.4.0 |
| <a name="module_tags"></a> [tags](#module\_tags) | cloudopsworks/tags/local | 1.0.10 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_api_gateway_account.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/api_gateway_account) | resource |
| [aws_api_gateway_api_key.api_keys](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/api_gateway_api_key) | resource |
| [aws_api_gateway_client_certificate.client](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/api_gateway_client_certificate) | resource |
| [aws_api_gateway_domain_name.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/api_gateway_domain_name) | resource |
| [aws_api_gateway_vpc_link.vpc_link](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/api_gateway_vpc_link) | resource |
| [aws_apigatewayv2_domain_name.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/apigatewayv2_domain_name) | resource |
| [aws_apigatewayv2_vpc_link.named](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/apigatewayv2_vpc_link) | resource |
| [aws_apigatewayv2_vpc_link.vpc_link](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/apigatewayv2_vpc_link) | resource |
| [aws_cloudcontrolapi_resource.portal_organization_discovery](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudcontrolapi_resource) | resource |
| [aws_iam_role.cloudwatch](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.cloudwatch](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_organizations_delegated_administrator.portal](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_delegated_administrator) | resource |
| [aws_ram_principal_association.portal_product](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ram_principal_association) | resource |
| [aws_ram_resource_association.portal_product](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ram_resource_association) | resource |
| [aws_ram_resource_share.portal_product](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ram_resource_share) | resource |
| [aws_ram_sharing_with_organization.portal](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ram_sharing_with_organization) | resource |
| [aws_security_group.apigw_http](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_security_group.named_link](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_security_group_rule.apigw_http_443](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group_rule) | resource |
| [aws_security_group_rule.apigw_http_80](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group_rule) | resource |
| [aws_vpc_security_group_egress_rule.named_link](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [awscc_apiportal_discovery_enablement.portal_organization_discovery_enablement](https://registry.terraform.io/providers/hashicorp/awscc/latest/docs/resources/apiportal_discovery_enablement) | resource |
| [awscc_apiportal_product.portal_product](https://registry.terraform.io/providers/hashicorp/awscc/latest/docs/resources/apiportal_product) | resource |
| [awscc_apiportal_product_managed_api_association.portal_product_membership](https://registry.terraform.io/providers/hashicorp/awscc/latest/docs/resources/apiportal_product_managed_api_association) | resource |
| [aws_iam_policy_document.assume_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.cloudwatch](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |
| [aws_security_group.named_link](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/security_group) | data source |
| [aws_subnet.named_link](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/subnet) | data source |
| [aws_vpc.apigw_http_vpc](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/vpc) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_acm_certificate_arn"></a> [acm\_certificate\_arn](#input\_acm\_certificate\_arn) | (Optional) Shared ACM certificate ARN for API Gateway custom domains. Default: "" | `string` | `""` | no |
| <a name="input_alerts"></a> [alerts](#input\_alerts) | (Optional) Alert settings forwarded to the ACM certificate helper module. Default: {} | <pre>object({<br/>    enabled       = optional(bool, false)<br/>    priority      = optional(number, 3)<br/>    sns_topic_arn = optional(string, "")<br/>  })</pre> | `{}` | no |
| <a name="input_api_keys"></a> [api\_keys](#input\_api\_keys) | (Optional) API Gateway API key definitions keyed by identifier. Default: {} | <pre>map(object({<br/>    description = string<br/>    enabled     = optional(bool, true)<br/>    value       = optional(string, null)<br/>  }))</pre> | `{}` | no |
| <a name="input_apigw_domains"></a> [apigw\_domains](#input\_apigw\_domains) | (Optional) API Gateway custom domains to create. Default: [] | <pre>list(object({<br/>    domain_name          = string<br/>    version              = optional(number, 1)<br/>    acm_certificate_arn  = optional(string, "")<br/>    endpoint_type        = optional(string, "")<br/>    security_policy      = optional(string, "")<br/>    endpoint_access_mode = optional(string)<br/>    ip_address_type      = optional(string, "ipv4")<br/>    mutual_tls           = optional(map(string), {})<br/>  }))</pre> | `[]` | no |
| <a name="input_client_certificates"></a> [client\_certificates](#input\_client\_certificates) | (Optional) API Gateway client certificate descriptions keyed by certificate identifier. Default: {} | `map(string)` | `{}` | no |
| <a name="input_cloudwatch_role_enabled"></a> [cloudwatch\_role\_enabled](#input\_cloudwatch\_role\_enabled) | (Optional) Create the IAM role and API Gateway account setting for CloudWatch logging. Default: true | `bool` | `true` | no |
| <a name="input_cross_account_acm"></a> [cross\_account\_acm](#input\_cross\_account\_acm) | (Optional) Validate the ACM certificate through Route 53 using the aws.cross\_account provider alias. Default: false | `bool` | `false` | no |
| <a name="input_domain_zone"></a> [domain\_zone](#input\_domain\_zone) | (Required) Base DNS zone appended to each apigw\_domains entry. | `string` | n/a | yes |
| <a name="input_endpoint_config_types"></a> [endpoint\_config\_types](#input\_endpoint\_config\_types) | (Optional) Default endpoint types for API Gateway custom domains. Default: ["REGIONAL"] | `list(string)` | <pre>[<br/>  "REGIONAL"<br/>]</pre> | no |
| <a name="input_extra_tags"></a> [extra\_tags](#input\_extra\_tags) | Extra tags to add to the resources | `map(string)` | `{}` | no |
| <a name="input_http_vpc_link"></a> [http\_vpc\_link](#input\_http\_vpc\_link) | (Optional) Existing single-link configuration for HTTP APIs. Default: {} | `any` | `{}` | no |
| <a name="input_is_hub"></a> [is\_hub](#input\_is\_hub) | Is this a hub or spoke configuration? | `bool` | `false` | no |
| <a name="input_name_prefix"></a> [name\_prefix](#input\_name\_prefix) | (Optional) Prefix added to generated resource names. Default: "" | `string` | `""` | no |
| <a name="input_org"></a> [org](#input\_org) | Organization details | <pre>object({<br/>    organization_name = string<br/>    organization_unit = string<br/>    environment_type  = string<br/>    environment_name  = string<br/>  })</pre> | n/a | yes |
| <a name="input_portal_organization"></a> [portal\_organization](#input\_portal\_organization) | (Optional) AWS API Portal organization settings for delegated administrators, RAM sharing and regional discovery. Default: {} | <pre>object({<br/>    delegated_administrator_account_ids = optional(set(string), [])<br/>    enable_ram_sharing                  = optional(bool, false)<br/>    discovery = optional(object({<br/>      sources           = set(string)<br/>      features          = optional(set(string), [])<br/>      manage_enablement = optional(bool, false)<br/>      include = optional(object({<br/>        organizational_unit_ids = optional(set(string), [])<br/>        account_ids             = optional(set(string), [])<br/>      }))<br/>      exclude = optional(object({<br/>        organizational_unit_ids = optional(set(string), [])<br/>        account_ids             = optional(set(string), [])<br/>        resource_arns           = optional(set(string), [])<br/>      }))<br/>    }))<br/>  })</pre> | `{}` | no |
| <a name="input_portal_products"></a> [portal\_products](#input\_portal\_products) | (Optional) AWS API Portal products with managed API membership and RAM sharing, keyed by a stable name. Default: {} | <pre>map(object({<br/>    display_name = string<br/>    description  = optional(string)<br/>    membership = optional(object({<br/>      managed_api_ids = set(string)<br/>    }))<br/>    ram_share = optional(object({<br/>      name                      = optional(string)<br/>      principals                = map(string)<br/>      allow_external_principals = optional(bool, false)<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_rest_vpc_link_arn"></a> [rest\_vpc\_link\_arn](#input\_rest\_vpc\_link\_arn) | (Optional) Network Load Balancer ARN used to create a REST VPC link V1. Default: "" | `string` | `""` | no |
| <a name="input_security_policy"></a> [security\_policy](#input\_security\_policy) | (Optional) Shared REST custom-domain TLS policy override. An empty string selects an enhanced policy by endpoint type. HTTP domains always use TLS\_1\_2. | `string` | `""` | no |
| <a name="input_spoke_def"></a> [spoke\_def](#input\_spoke\_def) | Spoke ID Number, must be a 3 digit number | `string` | `"001"` | no |
| <a name="input_vpc_links_v2"></a> [vpc\_links\_v2](#input\_vpc\_links\_v2) | (Optional) VPC links V2 for REST and HTTP APIs. Each AWS link name is the configured key followed by the full system name. Default: {} | <pre>map(object({<br/>    subnet_ids         = set(string)<br/>    vpc_id             = optional(string)<br/>    security_group_ids = optional(set(string), [])<br/>    security_groups    = optional(list(string), [])<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_apigw_account"></a> [apigw\_account](#output\_apigw\_account) | API Gateway account settings with the CloudWatch role ARN and throttle limits, empty when cloudwatch\_role\_enabled is false |
| <a name="output_apigw_domains"></a> [apigw\_domains](#output\_apigw\_domains) | REST API (version 1) custom domains keyed by fully qualified domain name, with ARN, ID, and CloudFront and regional endpoint details |
| <a name="output_apigw_http_vpc_link_id"></a> [apigw\_http\_vpc\_link\_id](#output\_apigw\_http\_vpc\_link\_id) | ID of the HTTP API VPC Link, null when http\_vpc\_link is empty |
| <a name="output_apigw_http_vpc_link_name"></a> [apigw\_http\_vpc\_link\_name](#output\_apigw\_http\_vpc\_link\_name) | Name of the HTTP API VPC Link, null when http\_vpc\_link is empty |
| <a name="output_apigw_rest_vpc_link_id"></a> [apigw\_rest\_vpc\_link\_id](#output\_apigw\_rest\_vpc\_link\_id) | ID of the REST API VPC Link, null when rest\_vpc\_link\_arn is empty |
| <a name="output_apigw_rest_vpc_link_name"></a> [apigw\_rest\_vpc\_link\_name](#output\_apigw\_rest\_vpc\_link\_name) | Name of the REST API VPC Link, null when rest\_vpc\_link\_arn is empty |
| <a name="output_apigw_role_arn"></a> [apigw\_role\_arn](#output\_apigw\_role\_arn) | ARN of the API Gateway CloudWatch logging IAM role, null when cloudwatch\_role\_enabled is false |
| <a name="output_apigw_vpc_links_v2"></a> [apigw\_vpc\_links\_v2](#output\_apigw\_vpc\_links\_v2) | VPC links V2 indexed by their configured keys, with each link's ID, AWS name, and attached security group IDs. |
| <a name="output_client_certificates"></a> [client\_certificates](#output\_client\_certificates) | API Gateway client certificates keyed by identifier, with ARN, creation and expiration dates, and PEM-encoded public certificate |
| <a name="output_portal_organization_discovery_arn"></a> [portal\_organization\_discovery\_arn](#output\_portal\_organization\_discovery\_arn) | ARN of the regional API Portal organization discovery configuration, or null when omitted. |
| <a name="output_portal_products"></a> [portal\_products](#output\_portal\_products) | API Portal products keyed by configured product key, with the product ID, product ARN, and optional RAM share ARN. |
