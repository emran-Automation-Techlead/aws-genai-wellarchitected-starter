# Architecture

```mermaid
flowchart TD
    subgraph Customer["Customer workflow"]
        U[User / app] -->|query| API[API Gateway / app layer]
    end

    subgraph AWS["AWS account — reference architecture"]
        API --> GR1[Bedrock Guardrail\nPII / denied topics]
        GR1 --> RAG[Bedrock Agent Runtime\nRetrieveAndGenerate]
        RAG --> KB[Bedrock Knowledge Base]
        KB --> VEC[(OpenSearch Serverless\nvector collection)]
        RAG --> FM[Bedrock Foundation Model\nAnthropic Claude]
        RAG --> GR2[Bedrock Guardrail\ngrounding + relevance filter]
        GR2 -->|allowed| API
        GR2 -.->|abstain / blocked| API

        S3[(S3: source documents)] -->|ObjectCreated event| LAM[Lambda: sync ingestion job]
        LAM --> KB
        S3 -. lifecycle: 90d -> IA, 365d -> Glacier .-> S3

        CW[CloudWatch dashboards + alarms] -.-> RAG
        CW -.-> LAM
        BUD[AWS Budget: monthly ceiling + 80% alert] -.-> AWS
    end

    AWS -.->|VPC interface endpoints, no public path| VPC[(Private subnets, 2 AZ)]
```

**Request flow:** user query → app layer → Bedrock Guardrail (input screening) →
Bedrock `RetrieveAndGenerate` → Knowledge Base queries the OpenSearch Serverless
vector collection → foundation model generates an answer from retrieved chunks →
Bedrock Guardrail (output screening: PII, grounding, relevance) → response, or an
explicit abstention if evidence is weak.

**Ingestion flow:** a document lands in S3 → an `ObjectCreated` event triggers a
Lambda → the Lambda starts a Bedrock Knowledge Base ingestion job → the vector
collection is updated — no manual "re-sync" step.

**Cross-cutting:** every component sits in private subnets reachable only through
VPC interface endpoints (no NAT, no public internet path for documents);
CloudWatch dashboards and alarms watch invocation volume, latency and guardrail
interventions; an AWS Budget alerts at 80% of a fixed monthly ceiling.
