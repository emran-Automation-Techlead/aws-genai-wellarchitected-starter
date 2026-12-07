variable "project_name" {
  description = "Short name used as a prefix for every resource (Operational Excellence: consistent naming/tagging)."
  type        = string
  default     = "genai-poc"
}

variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment tag (dev/staging/prod) — drives cost and retention defaults (Cost Optimization)."
  type        = string
  default     = "dev"
}

variable "bedrock_foundation_model_id" {
  description = "Bedrock foundation model used for generation."
  type        = string
  default     = "anthropic.claude-3-5-sonnet-20241022-v2:0"
}

variable "monthly_budget_usd" {
  description = "Monthly AWS Budget ceiling for this workload, in USD (Cost Optimization guardrail)."
  type        = number
  default     = 150
}

variable "enable_provisioned_throughput" {
  description = "Use Bedrock provisioned throughput instead of on-demand. Off by default: on-demand is the right starting point for a PoV; this flag documents the scale-up decision for FinOps conversations."
  type        = bool
  default     = false
}

variable "alarm_email" {
  description = "Email address for CloudWatch/Budget alarm notifications (Operational Excellence)."
  type        = string
  default     = "ops-team@example.com"
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
  default = {
    Project   = "aws-genai-wellarchitected-starter"
    ManagedBy = "terraform"
  }
}
