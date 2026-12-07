# Observability module
# Pillar: Operational Excellence. Alarms exist before go-live.

resource "aws_sns_topic" "alarms" {
  name = "${var.name_prefix}-alarms"
}

# AWS emails a confirmation link; nothing is delivered until it is clicked.
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alarms.arn
  protocol  = "email"
  endpoint  = var.alarm_email
}

resource "aws_cloudwatch_metric_alarm" "bedrock_throttles" {
  alarm_name          = "${var.name_prefix}-bedrock-throttles"
  alarm_description   = "Bedrock is throttling model requests. Check quotas."
  namespace           = "AWS/Bedrock"
  metric_name         = "InvocationThrottles"
  dimensions          = { ModelId = var.inference_profile_id }
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 5
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alarms.arn]
}

resource "aws_cloudwatch_metric_alarm" "ingestion_errors" {
  alarm_name          = "${var.name_prefix}-ingestion-errors"
  alarm_description   = "The Knowledge Base sync Lambda is failing."
  namespace           = "AWS/Lambda"
  metric_name         = "Errors"
  dimensions          = { FunctionName = var.lambda_function_name }
  statistic           = "Sum"
  period              = 900
  evaluation_periods  = 1
  threshold           = 2
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alarms.arn]
}

resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = "${var.name_prefix}-genai"

  dashboard_body = jsonencode({
    widgets = [
      {
        type = "metric", x = 0, y = 0, width = 8, height = 6
        properties = {
          title  = "Model invocations"
          region = var.aws_region
          stat   = "Sum"
          period = 300
          metrics = [
            ["AWS/Bedrock", "Invocations", "ModelId", var.inference_profile_id],
            ["AWS/Bedrock", "InvocationThrottles", "ModelId", var.inference_profile_id],
          ]
        }
      },
      {
        type = "metric", x = 8, y = 0, width = 8, height = 6
        properties = {
          title   = "Model latency (ms)"
          region  = var.aws_region
          stat    = "Average"
          period  = 300
          metrics = [["AWS/Bedrock", "InvocationLatency", "ModelId", var.inference_profile_id]]
        }
      },
      {
        type = "metric", x = 16, y = 0, width = 8, height = 6
        properties = {
          title  = "Guardrail interventions"
          region = var.aws_region
          metrics = [[{
            expression = "SEARCH('{AWS/Bedrock/Guardrails,Operation} MetricName=\"InvocationsIntervened\"', 'Sum', 300)"
            id         = "interventions"
          }]]
        }
      }
    ]
  })
}
