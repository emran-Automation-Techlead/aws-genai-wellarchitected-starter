terraform {
  required_version = ">= 1.7.0"

  required_providers {
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = local.common_tags
  }
}

data "aws_caller_identity" "current" {}

locals {
  name_prefix = "${var.project_name}-${var.environment}"
  common_tags = merge(var.tags, { Environment = var.environment })
  model_arn   = "arn:aws:bedrock:${var.aws_region}:${data.aws_caller_identity.current.account_id}:inference-profile/${var.inference_profile_id}"
}

# Performance Efficiency + Cost Optimization: S3 documents, S3 Vectors index and
# the Bedrock Knowledge Base. Nothing here runs (or bills for compute) while idle.
module "knowledge_base" {
  source        = "./modules/knowledge_base"
  name_prefix   = local.name_prefix
  force_destroy = var.force_destroy
}

# Operational Excellence: a document upload or deletion re-syncs the index.
module "ingestion" {
  source               = "./modules/ingestion"
  name_prefix          = local.name_prefix
  documents_bucket_id  = module.knowledge_base.documents_bucket_id
  documents_bucket_arn = module.knowledge_base.documents_bucket_arn
  knowledge_base_id    = module.knowledge_base.knowledge_base_id
  knowledge_base_arn   = module.knowledge_base.knowledge_base_arn
  data_source_id       = module.knowledge_base.data_source_id
}

# Security / Responsible AI: PII, prompt attacks, denied topics, grounding.
module "guardrails" {
  source      = "./modules/guardrails"
  name_prefix = local.name_prefix
}

# Operational Excellence: dashboard and alarms.
module "observability" {
  source               = "./modules/observability"
  name_prefix          = local.name_prefix
  aws_region           = var.aws_region
  inference_profile_id = var.inference_profile_id
  lambda_function_name = module.ingestion.ingestion_lambda_name
  alarm_email          = var.alarm_email
}

# Cost Optimization: budget alerts and storage lifecycle rules.
module "finops" {
  source              = "./modules/finops"
  name_prefix         = local.name_prefix
  monthly_budget_usd  = var.monthly_budget_usd
  alarm_email         = var.alarm_email
  documents_bucket_id = module.knowledge_base.documents_bucket_id
}

# Security (optional): a private path to Bedrock for an application that runs
# inside a VPC. Off by default because interface endpoints bill by the hour.
module "networking" {
  source      = "./modules/networking"
  count       = var.enable_private_networking ? 1 : 0
  name_prefix = local.name_prefix
  aws_region  = var.aws_region
}
