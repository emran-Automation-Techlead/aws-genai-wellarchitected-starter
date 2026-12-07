# AWS GenAI Well-Architected Starter

A reference architecture and working proof-of-value for standing up an enterprise
**Amazon Bedrock RAG assistant** on AWS, designed around the **AWS Well-Architected
Framework** rather than bolted on after the fact. Built for the kind of engagement an
AWS Partner runs every week: a customer has documents, a compliance requirement and a
business case to prove — this repo is the day-one architecture and the day-one demo.

Every piece of infrastructure is annotated with *which* Well-Architected pillar it
exists for, so the repo doubles as a technical-discovery artifact: walk a customer
through `docs/well-architected-mapping.md` on a whiteboard, then run the demo in
`app/` to show it working, in the same session.

> Built with [Claude Code](https://claude.com/claude-code) end-to-end — architecture,
> Terraform, application code and tests were all stood up and iterated through
> AI-assisted "vibe coding," the same workflow this is meant to demonstrate.

## What this is

A small, opinionated reference platform, not a toy chatbot:

- **Retrieval-augmented generation on Amazon Bedrock** — a Knowledge Base backed by
  an OpenSearch Serverless vector collection, queried through `bedrock-runtime`'s
  `RetrieveAndGenerate` API, with a Bedrock Guardrail attached for grounding,
  PII redaction and denied-topic filtering.
- **Infrastructure as code (Terraform)** for every AWS resource: networking,
  ingestion, the knowledge base, guardrails, observability and cost controls —
  each its own module, each with a one-line comment on the Well-Architected pillar
  it serves.
- **A runnable proof-of-value app** (`app/bedrock_rag_agent.py`) that works two ways:
  - **Live mode** — talks to real Bedrock APIs when AWS credentials are present.
  - **Offline demo mode** — a local, credential-free fallback (same interface, a
    stubbed retriever + model) so the architecture and guardrail logic can be
    demoed, reviewed or unit-tested without an AWS account in front of you —
    exactly the constraint of a first customer call before a sandbox account exists.
- **An evaluation harness** (`app/eval/offline_tests.py`) — grounding checks,
  abstention-on-weak-evidence, and a prompt-injection screen, run as part of CI.
- **A FinOps module** — budget alarms, Bedrock on-demand vs. provisioned-throughput
  cost notes, and S3/OpenSearch lifecycle rules, because "cost" in Well-Architected
  is a design input, not an afterthought.

## Repository layout

```
terraform/
  main.tf                   # root module: wires the sub-modules together
  variables.tf / outputs.tf
  modules/
    networking/              # VPC, private subnets, VPC endpoints (Reliability, Security)
    knowledge_base/           # S3 data source, OpenSearch Serverless, Bedrock Knowledge Base (Performance Efficiency)
    ingestion/                # Lambda ingestion + sync pipeline (Operational Excellence)
    guardrails/               # Bedrock Guardrail config: PII, denied topics, grounding (Security, Responsible AI)
    observability/            # CloudWatch dashboards, alarms, OpenTelemetry tracing (Operational Excellence)
    finops/                   # Budgets, cost alarms, lifecycle policies (Cost Optimization)
app/
  bedrock_rag_agent.py        # the RAG agent: live Bedrock client or offline stub
  guardrails.py                # client-side grounding/abstention/PII checks, mirrors the Bedrock Guardrail
  eval/offline_tests.py        # pytest suite: grounding, abstention, injection screening
  requirements.txt
docs/
  well-architected-mapping.md  # every resource/decision mapped to a pillar, for discovery workshops
  discovery-to-pov-workflow.md # how this repo is meant to be used in a customer engagement
architecture/
  architecture-diagram.md      # Mermaid diagram of the full data + request flow
```

## Quickstart (offline demo mode — no AWS account needed)

```bash
cd app
pip install -r requirements.txt
python bedrock_rag_agent.py --mode offline --query "What is our data retention policy?"
```

## Quickstart (live mode — against a real Bedrock Knowledge Base)

```bash
cd terraform
terraform init
terraform plan -var="project_name=genai-poc" -var="aws_region=us-east-1"
terraform apply

cd ../app
export KNOWLEDGE_BASE_ID=$(terraform -chdir=../terraform output -raw knowledge_base_id)
python bedrock_rag_agent.py --mode live --query "What is our data retention policy?"
```

## Why this exists

Built as a portfolio project for Applied AI Engineer / AWS Solutions Architect roles
at AWS Partners — to show a design that starts from the Well-Architected Framework,
not one that gets a Well-Architected review bolted on afterward, and a workflow
(Claude Code, fast iteration, a runnable demo before the AWS account even exists)
built for getting a customer to a business case quickly.

## License

MIT — see `LICENSE`.
