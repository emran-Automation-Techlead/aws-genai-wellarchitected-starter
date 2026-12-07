# Guardrails module
# Pillar: Security / Responsible AI. app/guardrails.py implements a simplified
# local version of these checks for the offline demo.

resource "aws_bedrock_guardrail" "this" {
  name                      = "${var.name_prefix}-guardrail"
  blocked_input_messaging   = "This request can't be processed. It may contain sensitive or out-of-scope content."
  blocked_outputs_messaging = "I don't have grounded evidence to answer that confidently, so I'm not going to guess."

  content_policy_config {
    filters_config {
      type            = "PROMPT_ATTACK"
      input_strength  = "HIGH"
      output_strength = "NONE" # prompt-attack filtering applies to input only
    }
  }

  sensitive_information_policy_config {
    pii_entities_config {
      type   = "EMAIL"
      action = "ANONYMIZE"
    }
    pii_entities_config {
      type   = "US_SOCIAL_SECURITY_NUMBER"
      action = "BLOCK"
    }
    pii_entities_config {
      type   = "CREDIT_DEBIT_CARD_NUMBER"
      action = "BLOCK"
    }
  }

  topic_policy_config {
    topics_config {
      name       = "legal-advice"
      type       = "DENY"
      definition = "Requests for specific legal advice or representation."
      examples   = ["Should I sue my employer for this?"]
    }
  }

  contextual_grounding_policy_config {
    filters_config {
      type      = "GROUNDING"
      threshold = 0.75
    }
    filters_config {
      type      = "RELEVANCE"
      threshold = 0.6
    }
  }
}

# Callers use a numbered version, not DRAFT. A new version is published whenever
# the guardrail changes.
resource "aws_bedrock_guardrail_version" "this" {
  guardrail_arn = aws_bedrock_guardrail.this.guardrail_arn
  description   = "Published by Terraform"

  lifecycle {
    replace_triggered_by  = [aws_bedrock_guardrail.this]
    create_before_destroy = true
  }
}
