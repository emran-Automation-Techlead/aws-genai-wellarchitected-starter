output "knowledge_base_id" {
  description = "Bedrock Knowledge Base ID — export this and read it from the app layer."
  value       = module.knowledge_base.knowledge_base_id
}

output "documents_bucket_name" {
  description = "S3 bucket where source documents are uploaded for ingestion."
  value       = module.knowledge_base.documents_bucket_id
}

output "guardrail_id" {
  description = "Bedrock Guardrail ID applied to every RetrieveAndGenerate call."
  value       = module.guardrails.guardrail_id
}

output "monthly_budget_usd" {
  description = "Configured monthly cost ceiling for this workload."
  value       = var.monthly_budget_usd
}
