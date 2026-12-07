# Ingestion module
# Pillar: Operational Excellence. Document changes in S3 start a Knowledge Base
# sync, so there is no manual re-index step.

locals {
  function_name = "${var.name_prefix}-kb-sync"
}

data "archive_file" "handler" {
  type        = "zip"
  source_file = "${path.module}/lambda_src/handler.py"
  output_path = "${path.module}/build/handler.zip"
}

resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = 30
}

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
}

# Least privilege: start a sync on one knowledge base and write its own logs.
resource "aws_iam_role_policy" "ingestion_lambda" {
  name = "${var.name_prefix}-ingestion-policy"
  role = aws_iam_role.ingestion_lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["bedrock:StartIngestionJob"]
        Resource = var.knowledge_base_arn
      },
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.lambda.arn}:*"
      }
    ]
  })
}

resource "aws_lambda_function" "sync_knowledge_base" {
  function_name    = local.function_name
  role             = aws_iam_role.ingestion_lambda.arn
  runtime          = "python3.12"
  handler          = "handler.lambda_handler"
  timeout          = 60
  memory_size      = 128
  filename         = data.archive_file.handler.output_path
  source_code_hash = data.archive_file.handler.output_base64sha256

  environment {
    variables = {
      KNOWLEDGE_BASE_ID = var.knowledge_base_id
      DATA_SOURCE_ID    = var.data_source_id
    }
  }

  depends_on = [aws_cloudwatch_log_group.lambda, aws_iam_role_policy.ingestion_lambda]
}

resource "aws_lambda_permission" "allow_s3" {
  statement_id  = "AllowS3Invoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.sync_knowledge_base.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = var.documents_bucket_arn
}

resource "aws_s3_bucket_notification" "documents_changed" {
  bucket = var.documents_bucket_id

  lambda_function {
    lambda_function_arn = aws_lambda_function.sync_knowledge_base.arn
    events              = ["s3:ObjectCreated:*", "s3:ObjectRemoved:*"]
  }

  depends_on = [aws_lambda_permission.allow_s3]
}
