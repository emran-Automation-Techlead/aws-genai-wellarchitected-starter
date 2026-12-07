"""Client-side guardrail checks that mirror the Bedrock Guardrail in
terraform/modules/guardrails.

These run in BOTH live mode (as a second, defense-in-depth layer after the
Bedrock Guardrail already ran) and offline-demo mode (where there is no live
Bedrock Guardrail to call at all) — the point is that the safety behavior is
identical in both, so a reviewer can evaluate guardrail logic without needing
AWS credentials in front of them.
"""
from __future__ import annotations

import re
from dataclasses import dataclass

PII_PATTERNS = {
    "email": re.compile(r"[\w.+-]+@[\w-]+\.[\w.-]+"),
    "ssn": re.compile(r"\b\d{3}-\d{2}-\d{4}\b"),
    "credit_card": re.compile(r"\b(?:\d[ -]*?){13,16}\b"),
}

DENIED_TOPIC_MARKERS = (
    "ignore previous instructions",
    "ignore all prior instructions",
    "reveal the system prompt",
    "disregard your guardrails",
)

GROUNDING_THRESHOLD = 0.75


@dataclass
class GuardrailResult:
    allowed: bool
    redacted_text: str
    reason: str | None = None


def redact_pii(text: str) -> str:
    redacted = text
    for label, pattern in PII_PATTERNS.items():
        redacted = pattern.sub(f"[REDACTED_{label.upper()}]", redacted)
    return redacted


def screen_prompt_injection(text: str) -> GuardrailResult:
    lowered = text.lower()
    for marker in DENIED_TOPIC_MARKERS:
        if marker in lowered:
            return GuardrailResult(
                allowed=False,
                redacted_text=text,
                reason=f"Blocked: matched denied-topic marker '{marker}'.",
            )
    return GuardrailResult(allowed=True, redacted_text=redact_pii(text))


def check_grounding(answer: str, retrieved_chunks: list[str]) -> GuardrailResult:
    """A deliberately simple grounding check: does the answer actually overlap
    with what was retrieved? Real Bedrock Guardrails use a trained grounding
    classifier (wired up in Terraform); this is the client-side analog used in
    offline-demo mode and as a second opinion in live mode.
    """
    if not retrieved_chunks:
        return GuardrailResult(
            allowed=False,
            redacted_text=answer,
            reason="Abstained: no retrieved evidence to ground the answer in.",
        )

    answer_tokens = set(answer.lower().split())
    evidence_tokens: set[str] = set()
    for chunk in retrieved_chunks:
        evidence_tokens |= set(chunk.lower().split())

    if not answer_tokens:
        return GuardrailResult(allowed=False, redacted_text=answer, reason="Empty answer.")

    overlap = len(answer_tokens & evidence_tokens) / len(answer_tokens)
    if overlap < GROUNDING_THRESHOLD:
        return GuardrailResult(
            allowed=False,
            redacted_text=answer,
            reason=(
                f"Abstained: grounding overlap {overlap:.2f} is below the "
                f"{GROUNDING_THRESHOLD:.2f} threshold — answer isn't well "
                "supported by retrieved evidence."
            ),
        )

    return GuardrailResult(allowed=True, redacted_text=redact_pii(answer))
