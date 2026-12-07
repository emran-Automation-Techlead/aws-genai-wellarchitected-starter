terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

locals {
  name_prefix = "${var.project_name}-${var.environment}"
  common_tags = merge(var.tags, {
    Environment = var.environment
  })
}

# --- Reliability / Security pillars: network isolation for anything that touches
# --- customer documents or the vector store.
module "networking" {
  source      = "./modules/networking"
  name_prefix = local.name_prefix
  tags        = local.common_tags
}

# --- Performance Efficiency pillar: the retrieval layer — S3 data source,
# --- OpenSearch Serverless vector collection, Bedrock Knowledge Base.
module "knowledge_base" {
  source                      = "./modules/knowledge_base"
  name_prefix                 = local.name_prefix
  vpc_id                      = module.networking.vpc_id
  private_subnet_ids          = module.networking.private_subnet_ids
  bedrock_foundation_model_id = var.bedrock_foundation_model_id
  tags                        = local.common_tags
}

# --- Operational Excellence pillar: event-driven ingestion + knowledge-base sync.
module "ingestion" {
  source              = "./modules/ingestion"
  name_prefix         = local.name_prefix
  documents_bucket_arn = module.knowledge_base.documents_bucket_arn
  knowledge_base_id    = module.knowledge_base.knowledge_base_id
  tags                = local.common_tags
}

# --- Security / Responsible-AI pillar: Bedrock Guardrail — PII redaction,
# --- denied topics, grounding and contextual-relevance thresholds.
module "guardrails" {
  source      = "./modules/guardrails"
  name_prefix = local.name_prefix
  tags        = local.common_tags
}

# --- Operational Excellence pillar: dashboards, alarms, tracing.
module "observability" {
  source       = "./modules/observability"
  name_prefix  = local.name_prefix
  alarm_email  = var.alarm_email
  tags         = local.common_tags
}

# --- Cost Optimization pillar: budgets, lifecycle policies.
module "finops" {
  source             = "./modules/finops"
  name_prefix        = local.name_prefix
  monthly_budget_usd = var.monthly_budget_usd
  alarm_email        = var.alarm_email
  documents_bucket_id = module.knowledge_base.documents_bucket_id
  tags               = local.common_tags
}
