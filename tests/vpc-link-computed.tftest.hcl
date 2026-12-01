mock_provider "aws" {
  mock_data "aws_region" {
    defaults = { id = "us-east-1", region = "us-east-1", name = "us-east-1" }
  }
}

mock_provider "awscc" {}

run "plan_computed_vpc_subnet_and_security_group_ids" {
  command = plan

  module {
    source = "./tests/fixtures/vpc-link-computed"
  }

  assert {
    condition     = toset(keys(output.links)) == toset(["generated", "ids_as_list", "ids_as_set"])
    error_message = "Link keys must be known during planning when network IDs come from upstream resources."
  }
}
