# Plans the whole stack against a mocked AWS provider: no account, no cost.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b"]
    }
  }
}

variables {
  alarm_email = "ops@example.com"
}

run "default_stack_plans_without_a_vpc" {
  command = plan

  assert {
    condition     = length(module.networking) == 0
    error_message = "Private networking must be opt-in because it bills hourly."
  }

  assert {
    condition     = output.model_arn == "arn:aws:bedrock:us-east-1:123456789012:inference-profile/global.anthropic.claude-haiku-4-5-20251001-v1:0"
    error_message = "model_arn must be an inference profile ARN."
  }
}

run "private_networking_can_be_enabled" {
  command = plan

  variables {
    enable_private_networking = true
  }

  assert {
    condition     = length(module.networking) == 1
    error_message = "Networking module was not created."
  }
}
