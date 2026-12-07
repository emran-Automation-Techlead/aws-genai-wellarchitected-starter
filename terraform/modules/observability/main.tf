# Observability module
# Pillar: Operational Excellence — you can't run what you can't see. Dashboards
# and alarms exist before go-live, not after the first incident.

resource "aws_cloudwatch_log_group" "app" {
  name              = "/genai/${var.name_prefix}/app"
  retention_in_days = 30
  tags              = var.tags
}

resource "aws_sns_topic" "alarms" {
  name = "${var.name_prefix}-alarms"
  tags = var.tags
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alarms.arn
  protocol  = "email"
  endpoint  = var.alarm_email
}

resource "aws_cloudwatch_metric_alarm" "bedrock_throttles" {
  alarm_name          = "${var.name_prefix}-bedrock-throttles"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods   = 1
  metric_name          = "ThrottlingCount"
  namespace            = "AWS/Bedrock"
  period               = 300
  statistic            = "Sum"
  threshold            = 5
  alarm_description    = "Bedrock Runtime is throttling requests — check provisioned throughput vs. on-demand capacity."
  alarm_actions        = [aws_sns_topic.alarms.arn]
  tags                 = var.tags
}

resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = "${var.name_prefix}-genai-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        properties = {
          title   = "Bedrock invocations & latency"
          metrics = [["AWS/Bedrock", "Invocations"], ["AWS/Bedrock", "InvocationLatency"]]
          period  = 300
          stat    = "Average"
          region  = "us-east-1"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        properties = {
          title   = "Guardrail interventions (blocked/anonymized)"
          metrics = [["AWS/Bedrock/Guardrails", "InterventionCount"]]
          period  = 300
          stat    = "Sum"
          region  = "us-east-1"
        }
      }
    ]
  })
}
