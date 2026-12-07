"""Live-mode and Lambda code paths, checked against the real AWS API models.

botocore's Stubber rejects requests whose shape the service would not accept,
so these catch wrong parameter names without an AWS account.
"""
import importlib.util
from pathlib import Path

import boto3
import pytest
from botocore.exceptions import ClientError
from botocore.stub import Stubber

from bedrock_rag_agent import answer_query

SETTINGS = {
    "KNOWLEDGE_BASE_ID": "KB12345678",
    "BEDROCK_MODEL_ARN": "arn:aws:bedrock:us-east-1:123456789012:inference-profile/example",
    "GUARDRAIL_ID": "abc123",
    "GUARDRAIL_VERSION": "1",
    "DATA_SOURCE_ID": "DS12345678",
}


@pytest.fixture(autouse=True)
def settings(monkeypatch):
    for name, value in SETTINGS.items():
        monkeypatch.setenv(name, value)


def stubbed(service):
    client = boto3.client(
        service, region_name="us-east-1", aws_access_key_id="test", aws_secret_access_key="test"
    )
    return client, Stubber(client)


def rag_response(text, uris, action="NONE"):
    references = [{"location": {"type": "S3", "s3Location": {"uri": uri}}} for uri in uris]
    return {
        "sessionId": "s-1",
        "output": {"text": text},
        "citations": [{"retrievedReferences": references}],
        "guardrailAction": action,
    }


def ask(response):
    client, stub = stubbed("bedrock-agent-runtime")
    stub.add_response("retrieve_and_generate", response)
    with stub:
        return answer_query("How long are documents kept?", mode="live", client=client)


def test_live_returns_a_cited_answer_even_when_reworded():
    result = ask(rag_response("Files stay for three months.", ["s3://docs/policy.pdf"]))
    assert result["answer"] == "Files stay for three months."
    assert result["sources"] == ["s3://docs/policy.pdf"]


def test_live_abstains_without_citations():
    assert ask(rag_response("Probably forever.", []))["answer"] is None


def test_live_respects_guardrail_intervention():
    result = ask(rag_response("blocked", ["s3://docs/policy.pdf"], action="INTERVENED"))
    assert result["answer"] is None
    assert "Guardrail" in result["reason"]


def test_live_requires_the_guardrail_setting(monkeypatch):
    monkeypatch.delenv("GUARDRAIL_ID")
    with pytest.raises(SystemExit, match="GUARDRAIL_ID"):
        answer_query("How long are documents kept?", mode="live")


def load_handler():
    path = Path(__file__).parents[1] / "terraform/modules/ingestion/lambda_src/handler.py"
    spec = importlib.util.spec_from_file_location("handler", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_lambda_starts_an_ingestion_job():
    client, stub = stubbed("bedrock-agent")
    job = {
        "knowledgeBaseId": "KB12345678",
        "dataSourceId": "DS12345678",
        "ingestionJobId": "JOB1234567",
        "status": "STARTING",
        "startedAt": "2026-01-01T00:00:00Z",
        "updatedAt": "2026-01-01T00:00:00Z",
    }
    stub.add_response(
        "start_ingestion_job",
        {"ingestionJob": job},
        {"knowledgeBaseId": "KB12345678", "dataSourceId": "DS12345678"},
    )
    with stub:
        assert load_handler().lambda_handler({}, None, client=client) == {"ingestionJobId": "JOB1234567"}


def test_lambda_lets_a_conflict_raise_so_the_event_is_retried():
    client, stub = stubbed("bedrock-agent")
    stub.add_client_error("start_ingestion_job", "ConflictException")
    with stub, pytest.raises(ClientError):
        load_handler().lambda_handler({}, None, client=client)
