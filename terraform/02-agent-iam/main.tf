data "aws_caller_identity" "current" {}

# When you are signed in through SSO or an assumed role, your caller ARN is a
# temporary session. This resolves it to the underlying role ARN.
data "aws_iam_session_context" "current" {
  arn = data.aws_caller_identity.current.arn
}

locals {
  account_id = data.aws_caller_identity.current.account_id

  trusted_principals = (
    length(var.trusted_principal_arns) > 0
    ? var.trusted_principal_arns
    : [data.aws_iam_session_context.current.issuer_arn]
  )

  log_group_arn         = "arn:aws:logs:${var.region}:${local.account_id}:log-group:${var.log_group_name}"
  inference_profile_arn = "arn:aws:bedrock:${var.region}:${local.account_id}:inference-profile/${var.bedrock_inference_profile_id}"
  foundation_model_id   = trimprefix(var.bedrock_inference_profile_id, "us.")
}

# --- Who can become the agent ------------------------------------------------

data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = local.trusted_principals
    }
  }
}

resource "aws_iam_role" "agent" {
  name                 = var.role_name
  description          = "Read-only diagnostic agent. Never attach write permissions here."
  assume_role_policy   = data.aws_iam_policy_document.trust.json
  max_session_duration = 3600

  lifecycle {
    precondition {
      condition     = !anytrue([for arn in local.trusted_principals : endswith(arn, ":root")])
      error_message = "The root user cannot assume roles. Run Terraform as an IAM user or SSO role, or set trusted_principal_arns."
    }
  }
}

# --- What the agent can do ---------------------------------------------------

data "aws_iam_policy_document" "agent" {
  # The profile and the models behind it are separate resources, and Bedrock
  # checks both. Allowing only the profile gives AccessDenied.
  statement {
    sid       = "InvokeInferenceProfile"
    actions   = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
    resources = [local.inference_profile_arn]
  }

  statement {
    sid     = "InvokeModelOnlyThroughProfile"
    actions = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
    resources = [
      for r in var.bedrock_destination_regions :
      "arn:aws:bedrock:${r}::foundation-model/${local.foundation_model_id}"
    ]

    condition {
      test     = "StringEquals"
      variable = "bedrock:InferenceProfileArn"
      values   = [local.inference_profile_arn]
    }
  }

  # These actions can't be usefully limited to single resources, so "*" is
  # required. The region condition is the limit that is available.
  statement {
    sid = "DescribeInfrastructure"
    actions = [
      "cloudwatch:DescribeAlarms",
      "cloudwatch:GetMetricData",
      "ec2:DescribeInstanceStatus",
      "ec2:DescribeInstances",
      "ec2:DescribeRouteTables",
      "ec2:DescribeSecurityGroups",
      "ec2:DescribeSubnets",
      "elasticloadbalancing:DescribeListeners",
      "elasticloadbalancing:DescribeLoadBalancers",
      "elasticloadbalancing:DescribeTargetGroups",
      "elasticloadbalancing:DescribeTargetHealth",
    ]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.region]
    }
  }

  # Logs do support resource limits, so the agent reads one log group only.
  statement {
    sid = "ReadAppLogs"
    actions = [
      "logs:DescribeLogStreams",
      "logs:FilterLogEvents",
      "logs:GetLogEvents",
    ]
    resources = [
      local.log_group_arn,
      "${local.log_group_arn}:*",
    ]
  }
}

resource "aws_iam_role_policy" "agent" {
  name   = "read-only-diagnostics"
  role   = aws_iam_role.agent.id
  policy = data.aws_iam_policy_document.agent.json
}
