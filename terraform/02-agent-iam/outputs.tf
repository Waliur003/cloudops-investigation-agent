output "agent_role_arn" {
  value = aws_iam_role.agent.arn
}

output "bedrock_model_id" {
  description = "Pass this to the agent as its model ID."
  value       = var.bedrock_inference_profile_id
}

output "agent_policy_json" {
  description = "The rendered policy, for review and for the README."
  value       = data.aws_iam_policy_document.agent.json
}
