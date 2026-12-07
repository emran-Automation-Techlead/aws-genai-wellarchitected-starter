output "knowledge_base_id" {
  value = aws_bedrockagent_knowledge_base.this.id
}

output "documents_bucket_arn" {
  value = aws_s3_bucket.documents.arn
}

output "documents_bucket_id" {
  value = aws_s3_bucket.documents.id
}
