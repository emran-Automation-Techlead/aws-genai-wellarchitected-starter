#!/usr/bin/env python3
"""Bedrock RAG agent — the proof-of-value half of this reference architecture.

Two modes, same interface, so the architecture can be reviewed and the guardrail
logic demoed before a real AWS account/Bedrock Knowledge Base exists:

    --mode live     Calls real Bedrock APIs (bedrock-agent-runtime
                     RetrieveAndGenerate) against the Knowledge Base built by
                     ../terraform. Needs AWS credentials + KNOWLEDGE_BASE_ID.

    --mode offline  No AWS credentials needed. A tiny local corpus + a stubbed
                     "model" stand in for Bedrock, so the retrieval, guardrail
                     and abstention logic can be exercised end-to-end in a demo
                     or in CI.

Usage:
    python bedrock_rag_agent.py --mode offline --query "What is our data retention policy?"
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from dataclasses import dataclass, field

from guardrails import check_grounding, screen_prompt_injection

# --- A tiny local "knowledge base" for offline-demo mode. In live mode this is
# --- replaced entirely by the Bedrock Knowledge Base built in terraform/.
OFFLINE_CORPUS = [
    {
        "id": "policy-data-retention-01",
        "text": (
            "Our data retention policy: customer documents ingested for "
            "retrieval-augmented generation are retained in S3 Standard for 90 "
            "days, transitioned to S3 Standard-IA for the next 275 days, then "
            "moved to S3 Glacier. Non-current object versions expire after 180 "
            "days under the same retention policy."
        ),
    },
    {
        "id": "policy-guardrails-02",
        "text": (
            "Every model response passes through a Bedrock Guardrail before it "
            "reaches the user: PII such as emails, SSNs and card numbers is "
            "anonymized or blocked, denied topics (legal advice, prompt-injection "
            "attempts) are refused, and a contextual-grounding filter requires at "
            "least 0.75 relevance between the answer and the retrieved evidence."
        ),
    },
    {
        "id": "policy-cost-03",
        "text": (
            "The workload runs Bedrock on-demand by default, with a monthly AWS "
            "Budget alarm at 80% forecasted spend. Provisioned throughput is only "
            "enabled once sustained request volume justifies the reserved-capacity "
            "cost, which is a decision made jointly with the customer's finance "
            "stakeholder."
        ),
    },
]


@dataclass
class RetrievalResult:
    chunks: list[str] = field(default_factory=list)
    sources: list[str] = field(default_factory=list)


STOPWORDS = {
    "a", "an", "and", "are", "as", "at", "be", "by", "do", "does", "for",
    "how", "i", "in", "is", "it", "of", "on", "our", "s", "that", "the",
    "this", "to", "we", "what", "when", "where", "which", "who", "why",
    "will", "with", "your",
}
MIN_SIGNIFICANT_OVERLAP = 2


def _significant_tokens(text: str) -> set[str]:
    return {
        token.strip(".,?!'\"")
        for token in text.lower().split()
        if token.strip(".,?!'\"") not in STOPWORDS and len(token) > 2
    }


def retrieve_offline(query: str, top_k: int = 2) -> RetrievalResult:
    """Deliberately simple keyword overlap retriever — a stand-in for the real
    OpenSearch Serverless vector search used in live mode. Stopwords are
    excluded and a minimum significant-token overlap is required, so an
    off-topic query (e.g. "capital of France") correctly retrieves nothing and
    the agent abstains, instead of matching on filler words. Enough to demo
    the retrieval -> generation -> guardrail flow without any external
    dependency.
    """
    query_tokens = _significant_tokens(query)
    scored = []
    for doc in OFFLINE_CORPUS:
        doc_tokens = _significant_tokens(doc["text"])
        score = len(query_tokens & doc_tokens)
        if score >= MIN_SIGNIFICANT_OVERLAP:
            scored.append((score, doc))
    scored.sort(key=lambda pair: pair[0], reverse=True)
    top = [doc for _, doc in scored[:top_k]]
    return RetrievalResult(
        chunks=[doc["text"] for doc in top],
        sources=[doc["id"] for doc in top],
    )


def generate_offline(query: str, retrieval: RetrievalResult) -> str:
    """Stand-in for a Bedrock foundation-model call: extractive, not generative,
    so the demo has no external model dependency. Live mode replaces this
    entirely with Bedrock's RetrieveAndGenerate.
    """
    if not retrieval.chunks:
        return ""
    # Naive extractive "generation": return the most relevant retrieved chunk.
    return retrieval.chunks[0]


def retrieve_and_generate_live(query: str, knowledge_base_id: str, guardrail_id: str | None = None):
    """Calls the real Bedrock Agent Runtime RetrieveAndGenerate API against the
    Knowledge Base provisioned by ../terraform. Requires AWS credentials.
    """
    import boto3  # imported lazily so offline mode never needs boto3 installed

    client = boto3.client("bedrock-agent-runtime")

    request = {
        "input": {"text": query},
        "retrieveAndGenerateConfiguration": {
            "type": "KNOWLEDGE_BASE",
            "knowledgeBaseConfiguration": {
                "knowledgeBaseId": knowledge_base_id,
                "modelArn": os.environ.get(
                    "BEDROCK_MODEL_ARN",
                    "arn:aws:bedrock:us-east-1::foundation-model/anthropic.claude-3-5-sonnet-20241022-v2:0",
                ),
            },
        },
    }
    if guardrail_id:
        request["retrieveAndGenerateConfiguration"]["knowledgeBaseConfiguration"][
            "generationConfiguration"
        ] = {"guardrailConfiguration": {"guardrailId": guardrail_id, "guardrailVersion": "DRAFT"}}

    response = client.retrieve_and_generate(**request)
    answer = response["output"]["text"]
    chunks = [
        citation["retrievedReferences"][0]["content"]["text"]
        for citation in response.get("citations", [])
        if citation.get("retrievedReferences")
    ]
    return answer, chunks


def answer_query(query: str, mode: str) -> dict:
    screen = screen_prompt_injection(query)
    if not screen.allowed:
        return {"answer": None, "reason": screen.reason, "sources": []}

    if mode == "offline":
        retrieval = retrieve_offline(query)
        raw_answer = generate_offline(query, retrieval)
        sources = retrieval.sources
        chunks = retrieval.chunks
    else:
        knowledge_base_id = os.environ.get("KNOWLEDGE_BASE_ID")
        if not knowledge_base_id:
            raise SystemExit(
                "KNOWLEDGE_BASE_ID is not set. Run `terraform apply` in ../terraform "
                "and export the output, or use --mode offline to demo without AWS."
            )
        raw_answer, chunks = retrieve_and_generate_live(
            query, knowledge_base_id, os.environ.get("GUARDRAIL_ID")
        )
        sources = [f"chunk-{i}" for i in range(len(chunks))]

    grounding = check_grounding(raw_answer, chunks)
    if not grounding.allowed:
        return {"answer": None, "reason": grounding.reason, "sources": sources}

    return {"answer": grounding.redacted_text, "reason": None, "sources": sources}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mode", choices=["offline", "live"], default="offline")
    parser.add_argument("--query", required=True)
    args = parser.parse_args()

    result = answer_query(args.query, args.mode)
    print(json.dumps(result, indent=2))

    if result["answer"] is None:
        sys.exit(1)


if __name__ == "__main__":
    main()
