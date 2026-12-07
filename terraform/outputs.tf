output "knowledge_base_id" {
  description = "Export as KNOWLEDGE_BASE_ID."
  value       = module.knowledge_base.knowledge_base_id
}

output "model_arn" {
  description = "Export as BEDROCK_MODEL_ARN."
  value       = local.model_arn
}

output "guardrail_id" {
  description = "Export as GUARDRAIL_ID."
  value       = module.guardrails.guardrail_id
}

output "guardrail_version" {
  description = "Export as GUARDRAIL_VERSION."
  value       = module.guardrails.guardrail_version
}

output "documents_bucket_name" {
  description = "Upload source documents here."
  value       = module.knowledge_base.documents_bucket_id
}
