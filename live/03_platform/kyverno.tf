# Kyverno (gitops apps/kyverno.yaml) verifies our images' cosign signatures and SBOM attestations
# (gitops platform/policies/verify-image-signatures.yaml, ADR-0015). It logs into ECR with this
# role (the policy's credentials.providers: [amazon]): no registry secret in the cluster.
#
# Read-only, and only our two repositories. The same read set app CI verifies with (00_bootstrap,
# app_ci_ecr_push): GetDownloadUrlForLayer downloads the signature itself; without it cosign lists
# the signatures but reports "no signatures found" (app CI, 2026-12-08, CloudTrail AccessDenied).
data "aws_iam_policy_document" "kyverno" {
  statement {
    sid       = "EcrLogin" # no resource-level permissions: it only returns a registry login
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "ReadSignaturesOfOurImages"
    actions = [
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:DescribeImages",
    ]
    resources = [
      for repo in ["backend", "frontend"] :
      "arn:${data.aws_partition.current.partition}:ecr:${var.region}:${data.aws_caller_identity.current.account_id}:repository/${var.project}/${repo}"
    ]
  }
}

# Two Kyverno components verify images: the admission controller when a Pod is created, and the
# reports controller when it rescans running Pods for the Audit reports. One role, one
# association each (the module creates one; the second is below). Service account names are the
# chart's defaults (kyverno chart 3.9.2, release "kyverno").
module "kyverno_role" {
  source = "../../modules/pod_identity_role"

  name                     = "${var.project}-kyverno"
  permissions_boundary_arn = data.aws_ssm_parameter.permissions_boundary_arn.insecure_value
  inline_policy_json       = data.aws_iam_policy_document.kyverno.json

  association = {
    cluster_name    = data.aws_eks_cluster.this.name
    namespace       = "kyverno"
    service_account = "kyverno-admission-controller"
  }
}

resource "aws_eks_pod_identity_association" "kyverno_reports_controller" {
  cluster_name    = data.aws_eks_cluster.this.name
  namespace       = "kyverno"
  service_account = "kyverno-reports-controller"
  role_arn        = module.kyverno_role.arn
}
