# AWS GenAI Well-Architected Starter

[![CI](https://github.com/emran-Automation-Techlead/aws-genai-wellarchitected-starter/actions/workflows/ci.yml/badge.svg)](https://github.com/emran-Automation-Techlead/aws-genai-wellarchitected-starter/actions/workflows/ci.yml)

A reference architecture for an **Amazon Bedrock retrieval-augmented generation (RAG)
assistant**, written in Terraform and Python and designed around the AWS
Well-Architected Framework. It answers questions from your own documents, cites its
sources, and declines to answer when it has no evidence.

![Architecture overview](docs/images/architecture.svg)

## Highlights

| Area | What is in the repo |
| --- | --- |
| RAG | Bedrock Knowledge Base, Titan Text Embeddings V2, Amazon S3 Vectors, `RetrieveAndGenerate` |
| Safety | Bedrock Guardrail (prompt attacks, PII, denied topics, grounding), citation requirement, abstention |
| Security | Least-privilege IAM, KMS encryption, TLS-only bucket policy, public access blocked, optional private endpoint |
| Operations | Event-driven re-indexing, CloudWatch dashboard, throttling and sync-failure alarms |
| Cost | No always-on compute by default, budget alerts, S3 lifecycle rules |
| Quality | 11 Python tests, mocked Terraform plan tests, CI on every push |

## Project status

| Checked automatically in CI | Not yet done |
| --- | --- |
| Offline demo and tests | Deployment to a real AWS account |
| AWS request shapes, validated against botocore's API models | Live answers from a real model |
| `terraform fmt`, `validate`, and a plan with a mocked provider | Measured quality, latency or cost |

This is a proof-of-value starter, not a production system.
See [limitations](#limitations).

## How a question is answered

![Query flow](docs/images/query-flow.svg)

## How documents get indexed

![Ingestion flow](docs/images/ingestion-flow.svg)

## Try it without an AWS account

Requires Python 3.10 or later.

```bash
pip install -r requirements-dev.txt
python app/bedrock_rag_agent.py --mode offline --query "What is our data retention policy?"
python app/bedrock_rag_agent.py --mode offline --query "What is the capital of France?"   # abstains, exit code 1
python -m pytest
```

![Offline and live modes](docs/images/modes.svg)

## Deploy to AWS

> This creates billable resources. Requires Terraform 1.7 or later, AWS credentials,
> and access to the Titan embedding model and your chosen Claude model in Bedrock.

```bash
cd terraform
terraform init
terraform apply -var="alarm_email=you@example.com" -var="force_destroy=true"
```

Confirm the SNS subscription email, upload a document, and wait for the sync to finish:

```bash
aws s3 cp ../my-policy.pdf "s3://$(terraform output -raw documents_bucket_name)/"
```

Then ask a question:

```bash
export KNOWLEDGE_BASE_ID=$(terraform output -raw knowledge_base_id)
export BEDROCK_MODEL_ARN=$(terraform output -raw model_arn)
export GUARDRAIL_ID=$(terraform output -raw guardrail_id)
export GUARDRAIL_VERSION=$(terraform output -raw guardrail_version)
python ../app/bedrock_rag_agent.py --mode live --query "How long do we keep documents?"
```

Remove everything with `terraform destroy -var="alarm_email=you@example.com"`.

## Repository layout

```
app/                      CLI agent (offline and live modes) and local guardrail checks
terraform/
  main.tf                 wires the modules together
  modules/
    knowledge_base/       S3 documents, S3 Vectors index, Bedrock Knowledge Base, IAM
    ingestion/            Lambda that re-syncs the index when documents change
    guardrails/           Bedrock Guardrail and published version
    observability/        CloudWatch dashboard, alarms, SNS
    finops/               AWS Budget and S3 lifecycle rules
    networking/           optional VPC and Bedrock interface endpoint
  tests/                  plan tests with a mocked AWS provider
tests/                    Python tests
docs/                     design decisions, Well-Architected mapping, engagement workflow
```

## Documentation

- [Design decisions and trade-offs](docs/design-decisions.md)
- [Well-Architected mapping](docs/well-architected-mapping.md)
- [From discovery workshop to proof of value](docs/discovery-to-pov-workflow.md)

## Limitations

- Not yet deployed to a live account, so IAM permissions, service quotas and model
  compatibility are unproven at runtime.
- No API or web front end; the interface is a command-line program.
- Offline mode uses keyword matching over three sample documents. It demonstrates
  control flow, not answer quality.
- The local prompt-injection screen is a short phrase list and easy to bypass; the
  Bedrock Guardrail is the real control.
- Every user can retrieve every document. There is no per-user access filtering.
- Terraform state is local. A team needs a remote backend with locking.
- The AWS Budget covers the whole account, not only this project.

## About

A portfolio project by Mohammed Imran Ali, built with AI assistance
([Claude Code](https://claude.com/claude-code)). MIT licensed, see `LICENSE`.
