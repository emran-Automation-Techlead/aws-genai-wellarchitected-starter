# FinOps module
# Pillar: Cost Optimization — a budget ceiling and storage lifecycle rules exist
# from day one, not as a reaction to the first surprise bill. This is the module a
# customer's finance stakeholder actually reads during a discovery workshop.

resource "aws_budgets_budget" "monthly_ceiling" {
  name         = "${var.name_prefix}-monthly-budget"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.alarm_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.alarm_email]
  }
}

# Move stale source documents to cheaper storage instead of leaving everything on
# S3 Standard indefinitely — a small, concrete cost lever worth naming out loud
# in a customer conversation.
resource "aws_s3_bucket_lifecycle_configuration" "documents" {
  bucket = var.documents_bucket_id

  rule {
    id     = "archive-stale-documents"
    status = "Enabled"

    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 365
      storage_class = "GLACIER"
    }

    noncurrent_version_expiration {
      noncurrent_days = 180
    }
  }
}
