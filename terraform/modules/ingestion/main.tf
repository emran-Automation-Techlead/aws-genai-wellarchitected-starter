# Ingestion module
# Pillar: Operational Excellence — ingestion is event-driven and the knowledge-base
# sync is automatic, so "add a document" never means a manual run-book step.

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "aws_iam_role" "ingestion_lambda" {
  name = "${var.name_prefix}-ingestion-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = var.tags
}

# Least-privilege: start/sync this knowledge base's ingestion job only — no
# wildcard Bedrock permissions (Security pillar).
resource "aws_iam_role_policy" "ingestion_lambda" {
  name = "${var.name_prefix}-ingestion-policy"
  role = aws_iam_role.ingestion_lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["bedrock:StartIngestionJob", "bedrock:GetIngestionJob"]
        Resource = "arn:aws:bedrock:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:knowledge-base/${var.knowledge_base_id}"
      },
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:ListBucket"]
        Resource = [var.documents_bucket_arn, "${var.documents_bucket_arn}/*"]
      },
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:*"
      }
    ]
  })
}

resource "aws_lambda_function" "sync_knowledge_base" {
  function_name = "${var.name_prefix}-kb-sync"
  role          = aws_iam_role.ingestion_lambda.arn
  runtime       = "python3.12"
  handler       = "handler.lambda_handler"
  timeout       = 60
  memory_size   = 256

  # Placeholder zip: the real build pipeline packages app/lambda/handler.py.
  # Kept as a tracked stub so `terraform plan` is meaningful without a build step.
  filename         = "${path.module}/handler_stub.zip"
  source_code_hash = filebase64sha256("${path.module}/handler_stub.zip")

  environment {
    variables = {
      KNOWLEDGE_BASE_ID = var.knowledge_base_id
    }
  }

  tags = var.tags
}

resource "aws_s3_bucket_notification" "documents_uploaded" {
  bucket = replace(var.documents_bucket_arn, "arn:aws:s3:::", "")

  lambda_function {
    lambda_function_arn = aws_lambda_function.sync_knowledge_base.arn
    events               = ["s3:ObjectCreated:*"]
  }

  depends_on = [aws_lambda_permission.allow_s3]
}

resource "aws_lambda_permission" "allow_s3" {
  statement_id  = "AllowS3Invoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.sync_knowledge_base.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = var.documents_bucket_arn
}
