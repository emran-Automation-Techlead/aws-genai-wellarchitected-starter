# Well-Architected mapping

Decisions in this repository mapped to the pillar they serve, for use in a technical
discovery conversation.

| Pillar | Decision | Where |
| --- | --- | --- |
| Operational Excellence | Document changes start a Knowledge Base sync automatically | `terraform/modules/ingestion` |
| Operational Excellence | Dashboard plus alarms for model throttling and sync failures | `terraform/modules/observability` |
| Operational Excellence | Tests and Terraform checks run on every push | `.github/workflows/ci.yml` |
| Security | Each IAM role is limited to the resources it uses | `modules/knowledge_base`, `modules/ingestion` |
| Security | KMS encryption, versioning, TLS-only policy, public access blocked | `modules/knowledge_base` |
| Security | Guardrail for prompt attacks, PII and denied topics | `modules/guardrails` |
| Security | Optional private path to Bedrock | `modules/networking` |
| Reliability | Managed, serverless services; failed sync events are retried | `modules/ingestion` |
| Reliability | The whole stack can be recreated from code | `terraform/` |
| Performance Efficiency | Model is a variable, so it can be matched to the task | `terraform/variables.tf` |
| Performance Efficiency | Managed retrieval with 1024-dimension embeddings | `modules/knowledge_base` |
| Cost Optimization | No always-on compute by default; on-demand model pricing | whole stack |
| Cost Optimization | Budget alerts at 80% forecast and 100% actual spend | `modules/finops` |
| Cost Optimization | Standard-IA after 90 days; old versions expire after 180 | `modules/finops` |
| Sustainability | Serverless services avoid idle capacity | whole stack |

Responsible AI cuts across the pillars: answers must be grounded and cited, and the
system says when it cannot answer.
