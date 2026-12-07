# Well-Architected mapping

Every Terraform module and a handful of application-layer decisions, mapped to the
pillar they serve. Written to be walked through on a call with a customer during
technical discovery — it's the same table whether the audience is an engineer or
a finance stakeholder.

| Pillar | Decision | Where |
| --- | --- | --- |
| **Security** | No public ingress; Bedrock/S3 traffic stays on the AWS network via VPC interface/gateway endpoints | `terraform/modules/networking` |
| **Security** | Least-privilege IAM: the Knowledge Base role reads only its own S3 bucket and queries only its own vector collection; the ingestion Lambda can start/get ingestion jobs for one Knowledge Base only | `terraform/modules/knowledge_base`, `terraform/modules/ingestion` |
| **Security / Responsible AI** | Bedrock Guardrail: PII anonymization/blocking, denied-topic filtering (legal advice, prompt injection), contextual grounding + relevance thresholds | `terraform/modules/guardrails`, mirrored client-side in `app/guardrails.py` |
| **Security** | S3 bucket: versioning, SSE-KMS encryption, all public access blocked | `terraform/modules/knowledge_base` |
| **Reliability** | Private subnets across 2 Availability Zones; OpenSearch Serverless scales without a single point of failure | `terraform/modules/networking`, `terraform/modules/knowledge_base` |
| **Performance Efficiency** | Serverless vector store (OpenSearch Serverless) — no cluster to size before the first real workload is known; on-demand Bedrock by default, provisioned throughput only once volume justifies it | `terraform/modules/knowledge_base`, `variables.tf` (`enable_provisioned_throughput`) |
| **Operational Excellence** | Event-driven ingestion: an S3 upload triggers a Lambda that starts the Knowledge Base sync automatically — no manual re-index step | `terraform/modules/ingestion` |
| **Operational Excellence** | CloudWatch dashboards (invocation volume/latency, guardrail interventions) and alarms (Bedrock throttling) wired up before go-live | `terraform/modules/observability` |
| **Operational Excellence** | Offline evaluation harness (grounding, abstention, injection screening) runnable without AWS credentials, so regressions are caught before they reach a live Bedrock Guardrail | `app/eval/offline_tests.py` |
| **Cost Optimization** | AWS Budget with an 80%-forecasted and 100%-actual alert; this is the one artifact that gets read out loud in a finance-stakeholder conversation | `terraform/modules/finops` |
| **Cost Optimization** | S3 lifecycle rules: Standard → Standard-IA at 90 days → Glacier at 365 days; non-current versions expire at 180 days | `terraform/modules/finops` |
| **Cost Optimization** | On-demand Bedrock is the default; provisioned throughput is an explicit, documented trade-off, not the starting point | `terraform/variables.tf` |

## What this mapping is for

A Well-Architected review done *after* a workload ships finds problems the
customer now has to retrofit. Walking this table during discovery — before a
single resource is created — turns the same checklist into the thing that scopes
the engagement: which pillar matters most to this customer, what it will cost to
satisfy it, and where the PoV can intentionally cut a corner (e.g., skip
provisioned throughput until volume is proven) versus where it shouldn't
(guardrails, least-privilege IAM, encryption — none of which are optional, even
in a two-week PoV).
