#!/usr/bin/env bash
# Run from the module root with Terragrunt, OpenTofu, Git, and jq installed.
set -euo pipefail

fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' EXIT
mkdir -p "$fixture/source" "$fixture/network" "$fixture/api" "$fixture/defaults"
cp ./*.tf "$fixture/source/"
cp -R .boilerplate tests "$fixture/source/"
git -C "$fixture/source" init -q
git -C "$fixture/source" add .
git -C "$fixture/source" -c user.name=Fixture -c user.email=fixture@example.com \
  -c commit.gpgsign=false commit -qm fixture

# The dependency stores only outputs in local state, without AWS providers.
touch "$fixture/network/terragrunt.hcl"
cat > "$fixture/root.hcl" <<'HCL'
generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "aws" {
  region = "us-east-1"
}
EOF
}
HCL
cat > "$fixture/network/main.tf" <<'HCL'
output "vpc_id"          { value = "vpc-01111111111111111" }
output "private_subnets" { value = ["subnet-01111111111111111"] }
output "intra_subnets"   { value = ["subnet-03333333333333333"] }
HCL
tofu -chdir="$fixture/network" apply -auto-approve >/dev/null

for scope in global env region spoke; do
  echo '{}' > "$fixture/$scope-tags.json"
done
cat > "$fixture/global-inputs.yaml" <<'YAML'
default:
  region: us-east-1
  sts_role_arn: arn:aws:iam::111122223333:role/Test
YAML
echo 'org: {}' > "$fixture/env-inputs.yaml"
echo 'region: eu-west-1' > "$fixture/region-inputs.yaml"
echo 'spoke: "001"' > "$fixture/spoke-inputs.yaml"

cd "$fixture/defaults"
terragrunt scaffold --no-hooks --non-interactive --root-file-name root.hcl \
  "git::file://$fixture/source//.?ref=HEAD"

# Deployment init loads the shipped tests alongside the generated AWS providers.
terragrunt init --non-interactive -backend=false -input=false
terragrunt validate --non-interactive

# The starter exposes the preferred group and preserves the original domain.
if ! grep -q '^api_gateway:' inputs.yaml || grep -Eq '^(domain_zone|apigw_domains):' inputs.yaml; then
  echo "The starter domain must be configured under api_gateway" >&2
  exit 1
fi
terragrunt render --json --non-interactive | jq -e '
  .locals.region_vars.region as $region |
  .inputs |
  $region == "eu-west-1" and
  .domain_zone == "example.com" and
  .cross_account_acm == false and
  has("security_policy") and .security_policy == null and
  (.apigw_domains | length == 1 and .[0].domain_name == "api" and (.[0].version // 1) == 1)'

# Enable the cross-account example directly from the generated starter.
sed -n '/^# cross_account:/,/^$/ { s/^\( *\)# /\1/p; }' inputs.yaml |
  sed 's/^  enabled: false/  enabled: true/' > cross-account-example.yaml
cat cross-account-example.yaml >> inputs.yaml
terragrunt render --json --non-interactive | jq -e '
  .locals.local_vars.cross_account as $settings |
  ($settings | keys == ["alias", "enabled", "region", "sts_role_arn"]) and
  $settings.enabled and .inputs.cross_account_acm and
  (.generate.provider_l.contents |
    contains("\"\($settings.alias)\"") and contains("\"\($settings.region)\"") and
    contains("\"\($settings.sts_role_arn)\""))'

# The flat layout remains valid for existing units.
cat > inputs.yaml <<'YAML'
domain_zone: legacy.example.com
apigw_domains: [{domain_name: old}]
rest_vpc_link_arn: arn:aws:elasticloadbalancing:us-east-1:111122223333:loadbalancer/net/legacy/0123456789abcdef
http_vpc_link:
  vpc_id: vpc-01111111111111111
  subnet_ids: [subnet-01111111111111111]
vpc_links_v2: {legacy: {subnet_ids: [subnet-01111111111111111]}}
portal_products: {old: {display_name: Legacy}}
portal_organization: {enable_ram_sharing: true}
name_prefix: unit-prefix
security_policy: TLS_1_2
YAML
terragrunt render --json --non-interactive | jq -e '
  .inputs |
  .domain_zone == "legacy.example.com" and
  .apigw_domains == [{domain_name: "old"}] and
  (.rest_vpc_link_arn | contains("/net/legacy/")) and
  .http_vpc_link.vpc_id == "vpc-01111111111111111" and
  .vpc_links_v2.legacy.subnet_ids == ["subnet-01111111111111111"] and
  .portal_products.old.display_name == "Legacy" and
  .portal_organization.enable_ram_sharing == true and
  .security_policy == "TLS_1_2" and
  .name_prefix == "unit-prefix"'

# Explicit empty grouped values also take precedence over the flat values.
cat >> inputs.yaml <<'YAML'
api_gateway:
  zone: preferred.example.com
  domains: []
  rest_vpc_link_arn: ""
  http_vpc_link: {}
  vpc_links_v2: {}
  portal_products: {}
  portal_organization: {}
  name_prefix: ignored
YAML
terragrunt render --json --non-interactive | jq -e '
  .inputs |
  .domain_zone == "preferred.example.com" and
  .apigw_domains == [] and
  .rest_vpc_link_arn == "" and
  .http_vpc_link == {} and
  .vpc_links_v2 == {} and
  .portal_products == {} and
  .portal_organization == {} and
  .name_prefix == "unit-prefix"'

cd "$fixture/api"
terragrunt scaffold --no-hooks --non-interactive --root-file-name root.hcl \
  --var vpc_link_v2_enabled=true --var vpc_link_v2_path=../network \
  --var vpc_linksv2_name=orders \
  "git::file://$fixture/source//.?ref=HEAD"
cat > inputs.yaml <<'YAML'
api_gateway:
  zone: example.com
  vpc_links_v2:
    orders:
      vpc_id: vpc-09999999999999999
      subnet_ids: [subnet-09999999999999999]
      security_group_ids: [sg-01111111111111111]
      security_groups: [orders-clients]
    billing:
      subnet_ids: [subnet-02222222222222222]
YAML

terragrunt render --json --non-interactive | jq -e '
  .inputs.vpc_links_v2 == {
    orders: {
      vpc_id: "vpc-01111111111111111",
      subnet_ids: ["subnet-01111111111111111"],
      security_group_ids: ["sg-01111111111111111"],
      security_groups: ["orders-clients"]
    },
    billing: { subnet_ids: ["subnet-02222222222222222"] }
  }'

# With no entry in inputs.yaml the dependency still supplies the selected link.
echo 'domain_zone: example.com' > inputs.yaml
terragrunt render --json --non-interactive | jq -e '
  .inputs.vpc_links_v2 == {
    orders: {vpc_id: "vpc-01111111111111111", subnet_ids: ["subnet-01111111111111111"]}
  }'

# Preserve an explicitly null entry for the module's input validation.
echo 'vpc_links_v2: {orders: null}' >> inputs.yaml
terragrunt render --json --non-interactive | jq -e '.inputs.vpc_links_v2 == {orders: null}'

mkdir "$fixture/intra" "$fixture/public"
cd "$fixture/intra"
terragrunt scaffold --no-hooks --non-interactive --root-file-name root.hcl \
  --var vpc_link_v2_enabled=true --var vpc_link_v2_path=../network \
  --var vpc_linkv2_subnet_type=intra "git::file://$fixture/source//.?ref=HEAD"
terragrunt render --json --non-interactive | jq -e '
  .inputs.vpc_links_v2.default.subnet_ids == ["subnet-03333333333333333"]'

cd "$fixture/public"
if terragrunt scaffold --no-hooks --non-interactive --root-file-name root.hcl \
  --var vpc_link_v2_enabled=true --var vpc_linkv2_subnet_type=public \
  "git::file://$fixture/source//.?ref=HEAD" > "$fixture/public.log" 2>&1; then
  echo "The V2 dependency scaffold accepted public subnets" >&2
  exit 1
fi
grep -F "Value 'public' is not a valid value for variable 'vpc_linkv2_subnet_type'" "$fixture/public.log"
