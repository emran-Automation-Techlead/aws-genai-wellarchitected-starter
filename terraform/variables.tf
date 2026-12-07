variable "project_name" {
  description = "Short prefix for every resource name."
  type        = string
  default     = "genai-poc"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,19}$", var.project_name))
    error_message = "Use 2-20 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "environment" {
  description = "Environment name, such as dev or prod."
  type        = string
  default     = "dev"
}

variable "aws_region" {
  description = "Region to deploy into. It must offer Bedrock Knowledge Bases and S3 Vectors."
  type        = string
  default     = "us-east-1"
}

variable "inference_profile_id" {
  description = "Bedrock inference profile used to generate answers. Use a regional prefix (us., eu.) if data residency matters."
  type        = string
  default     = "global.anthropic.claude-haiku-4-5-20251001-v1:0"
}

variable "alarm_email" {
  description = "Address that receives alarm and budget notifications."
  type        = string
}

variable "monthly_budget_usd" {
  description = "Monthly AWS Budget amount in USD (account-wide)."
  type        = number
  default     = 50
}

variable "enable_private_networking" {
  description = "Create a VPC with a private Bedrock endpoint."
  type        = bool
  default     = false
}

variable "force_destroy" {
  description = "Let terraform destroy delete non-empty buckets. Convenient for a PoV; set false for real data."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to every resource."
  type        = map(string)
  default = {
    Project   = "aws-genai-wellarchitected-starter"
    ManagedBy = "terraform"
  }
}
