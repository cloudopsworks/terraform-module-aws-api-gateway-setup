##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

terraform {
  required_providers {
    aws   = { source = "hashicorp/aws" }
    awscc = { source = "hashicorp/awscc" }
  }
}

resource "terraform_data" "network" {
  for_each = {
    vpc      = "vpc-0123456789abcdef0"
    subnet-1 = "subnet-01111111111111111"
    subnet-2 = "subnet-02222222222222222"
    group-1  = "sg-01111111111111111"
    group-2  = "sg-02222222222222222"
  }
  input = each.value
}

module "setup" {
  source = "../../.."
  providers = {
    aws               = aws
    aws.cross_account = aws
    awscc             = awscc
  }

  org = {
    organization_name = "example"
    organization_unit = "platform"
    environment_type  = "test"
    environment_name  = "test"
  }
  domain_zone             = "example.com"
  cloudwatch_role_enabled = false

  vpc_links_v2 = {
    ids_as_list = {
      subnet_ids = [tostring(terraform_data.network["subnet-1"].output)]
      security_group_ids = [
        tostring(terraform_data.network["group-1"].output),
        tostring(terraform_data.network["group-2"].output),
      ]
    }
    ids_as_set = {
      subnet_ids = [tostring(terraform_data.network["subnet-1"].output)]
      security_group_ids = toset([
        tostring(terraform_data.network["group-1"].output),
        tostring(terraform_data.network["group-2"].output),
      ])
    }
    generated = {
      vpc_id = tostring(terraform_data.network["vpc"].output)
      subnet_ids = [
        tostring(terraform_data.network["subnet-1"].output),
        tostring(terraform_data.network["subnet-2"].output),
      ]
    }
  }
}

output "links" {
  value = module.setup.apigw_vpc_links_v2
}
