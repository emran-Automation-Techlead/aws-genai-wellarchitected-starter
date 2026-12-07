#!/usr/bin/env python3
"""Bedrock RAG agent — the proof-of-value half of this reference architecture.

Two modes, same interface, so the architecture can be reviewed and the guardrail
logic demoed before a real AWS account/Bedrock Knowledge Base exists:

    --mode live     Calls real Bedrock APIs (bedrock-agent-runtime
                     RetrieveAndGenerate) against the Knowledge Base built by
                     ../terraform. Needs AWS credentials and the four
                     settings listed in LIVE_SETTINGS.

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

from guardrails import check_grounding, redact_pii, screen_prompt_injection

# --- A tiny local "knowledge base" for offline-demo mode. In live mode this is
# --- replaced entirely by the Bedrock Knowledge Base built in terraform/.
OFFLINE_CORPUS = [
    {
        "id": "policy-data-retention-01",
        "text": (
            "Our data retention policy: customer documents ingested for "
            "retrieval-augmented generation are retained in S3 Standard for 90 "
            "days, then moved to S3 Standard-IA. Non-current object versions "
            "expire after 180 days under the same retention policy."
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
    S3 Vectors search used in live mode. Stopwords are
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


LIVE_SETTINGS = ("KNOWLEDGE_BASE_ID", "BEDROCK_MODEL_ARN", "GUARDRAIL_ID", "GUARDRAIL_VERSION")


def retrieve_and_generate_live(query: str, settings: dict, client=None) -> dict:
    """Call Bedrock RetrieveAndGenerate with the guardrail attached."""
    if client is None:
        import boto3  # imported lazily so offline mode never needs boto3

        client = boto3.client("bedrock-agent-runtime")

    response = client.retrieve_and_generate(
        input={"text": query},
        retrieveAndGenerateConfiguration={
            "type": "KNOWLEDGE_BASE",
            "knowledgeBaseConfiguration": {
                "knowledgeBaseId": settings["KNOWLEDGE_BASE_ID"],
                "modelArn": settings["BEDROCK_MODEL_ARN"],
                "generationConfiguration": {
                    "guardrailConfiguration": {
                        "guardrailId": settings["GUARDRAIL_ID"],
                        "guardrailVersion": settings["GUARDRAIL_VERSION"],
                    }
                },
            },
        },
    )

    sources = []
    for citation in response.get("citations", []):
        for reference in citation.get("retrievedReferences", []):
            uri = reference.get("location", {}).get("s3Location", {}).get("uri")
            if uri and uri not in sources:
                sources.append(uri)

    return {
        "answer": response["output"]["text"],
        "sources": sources,
        "intervened": response.get("guardrailAction") == "INTERVENED",
    }


def _answer_live(query: str, client=None) -> dict:
    settings = {name: os.environ.get(name) for name in LIVE_SETTINGS}
    missing = [name for name, value in settings.items() if not value]
    if missing:
        raise SystemExit(
            f"Missing {', '.join(missing)}. Set them from the Terraform outputs, "
            "or use --mode offline to demo without AWS."
        )

    result = retrieve_and_generate_live(query, settings, client)
    # Grounding is scored by the Bedrock Guardrail. A word-overlap check would
    # reject correct answers that are simply worded differently from the source.
    if result["intervened"]:
        return {"answer": None, "reason": "Blocked by the Bedrock Guardrail.", "sources": result["sources"]}
    if not result["sources"]:
        return {"answer": None, "reason": "Abstained: the answer cites no source document.", "sources": []}
    return {"answer": redact_pii(result["answer"]), "reason": None, "sources": result["sources"]}


def answer_query(query: str, mode: str, client=None) -> dict:
    screen = screen_prompt_injection(query)
    if not screen.allowed:
        return {"answer": None, "reason": screen.reason, "sources": []}

    if mode == "live":
        return _answer_live(query, client)

    retrieval = retrieve_offline(query)
    grounding = check_grounding(generate_offline(query, retrieval), retrieval.chunks)
    if not grounding.allowed:
        return {"answer": None, "reason": grounding.reason, "sources": retrieval.sources}
    return {"answer": grounding.redacted_text, "reason": None, "sources": retrieval.sources}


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
