# tflint: catches what `terraform validate` cannot (validate only checks the code is
# well-formed). Run from the repo root for every layer and module:
#   tflint --init && tflint --recursive --config "$PWD/.tflint.hcl"
# CI: .github/workflows/terraform-lint.yml (same image and version).

config {
  # Also lint our own modules/ as called from live/ (with the real inputs). Community
  # modules (registry) are not ours to fix, so they are not followed.
  call_module_type = "local"
}

# Terraform language rules: unused variables/locals/data sources, missing types and
# descriptions, deprecated syntax, providers without a version constraint, ...
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

# AWS rules: values AWS would reject at apply time (invalid instance types, engine versions,
# names, ...) found at PR time instead. Pinned; signature-checked by tflint on download.
plugin "aws" {
  enabled = true
  version = "0.50.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
