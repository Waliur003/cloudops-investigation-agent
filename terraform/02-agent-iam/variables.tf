variable "region" {
  description = "Region the agent may inspect, and where it calls Bedrock."
  type        = string
  default     = "us-east-1"
}

variable "role_name" {
  description = "Name of the diagnostic agent's role."
  type        = string
  default     = "CloudOpsDiagnosticAgentRole"
}

variable "trusted_principal_arns" {
  description = "IAM users/roles allowed to assume the agent role. Empty = whoever runs terraform apply."
  type        = list(string)
  default     = []
}

variable "log_group_name" {
  description = "The only log group the agent may read. Must match 01-workload-sandbox."
  type        = string
  default     = "/aws/ec2/incident-lab"
}

variable "bedrock_inference_profile_id" {
  description = "US cross-region inference profile the agent may invoke."
  type        = string
  default     = "us.amazon.nova-pro-v1:0"

  validation {
    condition     = startswith(var.bedrock_inference_profile_id, "us.")
    error_message = "Use a US geo inference profile ID, which starts with \"us.\"."
  }
}

variable "bedrock_destination_regions" {
  description = "Regions the inference profile can route to from var.region. Check the model card when changing models."
  type        = list(string)
  default     = ["us-east-1", "us-east-2", "us-west-2"]
}
