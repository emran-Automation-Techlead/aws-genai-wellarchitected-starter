# Discovery-to-PoV workflow

How this repo is meant to be used in a real engagement, not just read as a
reference architecture.

## 1. Discovery workshop (day 1)

Walk `architecture/architecture-diagram.md` and `docs/well-architected-mapping.md`
with the customer's technical and business stakeholders. The goal is not to sell
the architecture — it's to find out which pillar the customer actually cares
about (a healthcare customer usually leads with Security; a startup usually leads
with Cost) and which constraints are real (does data have to stay in-region? is
there an existing OpenSearch/Elasticsearch investment to reuse instead of
provisioning a new vector store?).

## 2. Same-day proof of value

Before a sandbox AWS account even exists, run the agent in offline-demo mode
against a handful of the customer's own (non-sensitive, or synthetic) documents,
dropped straight into `OFFLINE_CORPUS`-shaped fixtures:

```bash
python app/bedrock_rag_agent.py --mode offline --query "<a real question their docs can answer>"
```

This is the "vibe coding" step — iterating the retrieval logic, the guardrail
rules and the demo questions live, in the room or on the call, with Claude Code,
until the demo answers the questions that actually matter to this customer. It
turns "we could build you a RAG assistant" into "here is your RAG assistant
answering your question, right now."

## 3. Sandbox deployment (week 1)

Once there's a sandbox account:

```bash
cd terraform
terraform init
terraform apply -var="project_name=<customer>-poc" -var="alarm_email=<customer-contact>@example.com"
```

Upload a small, real document set to the generated S3 bucket, confirm the
ingestion Lambda fires and the Knowledge Base syncs, then re-run the same CLI
in `--mode live` against the real Bedrock Knowledge Base and Guardrail.

## 4. Business case

Hand the customer three things from this repo, not a slide deck written from
scratch: the Well-Architected mapping table (what was built and why), the
CloudWatch dashboard (what it costs/performs like in the sandbox), and the AWS
Budget alarm thresholds (what it will cost at the next order of magnitude). That
is the SOW's technical appendix, not a follow-up deliverable.
