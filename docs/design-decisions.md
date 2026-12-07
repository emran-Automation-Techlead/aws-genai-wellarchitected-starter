# Design decisions and trade-offs

## Managed RAG instead of a framework

Bedrock Knowledge Bases handles chunking, embedding, retrieval and citations.
**Trade-off:** much less code to operate, but less control over chunking and ranking.
Move to a custom pipeline if evaluation shows retrieval is the weak point.

## Amazon S3 Vectors as the vector store

Pay for storage and queries, with no cluster to size, and Terraform can create the
index directly. **Trade-off:** fewer search features and higher latency than
OpenSearch. Choose OpenSearch if you need hybrid keyword and vector search, high
query rates or very low latency.

## A small model by default

Claude Haiku keeps proof-of-value cost low. `inference_profile_id` is a variable, so
a larger model can be compared on the same questions. The default `global.` profile
may route requests outside your region; use a regional profile where residency matters.

## Guardrail versions are published

The app calls a numbered guardrail version, never `DRAFT`, so editing the policy
cannot silently change behaviour mid-session.

## Grounding is scored by Bedrock in live mode

The offline demo uses word overlap. Applying that to real model output would reject
correct answers that are reworded, so live mode relies on the guardrail's contextual
grounding filter and on the presence of citations.

## No Glacier tier for source documents

Archived objects cannot be read during a re-sync. Current documents move only to
Standard-IA; old versions are expired.

## Private networking is optional

The command-line app does not run inside a VPC, so a VPC would add hourly endpoint
cost without protecting anything. Enable it when the application layer moves into one.

## Sync failures are retried, not swallowed

Only one ingestion job can run at a time. The Lambda lets the conflict error raise so
the S3 event is retried. A burst of uploads can still exhaust retries; the error alarm
reports it. A queue with batching would be the production answer.

## What production would add

An authenticated API, per-user document filtering, remote Terraform state, an
evaluation set with measured retrieval and answer quality, model invocation logging,
and a deployment pipeline using short-lived credentials (OIDC).
