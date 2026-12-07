output "ingestion_lambda_name" {
  value = aws_lambda_function.sync_knowledge_base.function_name
}
