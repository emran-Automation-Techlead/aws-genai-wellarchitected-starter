"""Start a Bedrock Knowledge Base sync when documents change in S3.

If a sync is already running, Bedrock raises ConflictException. The error is
deliberately not caught: Lambda retries asynchronous S3 events, so the change is
picked up by a later sync, and repeated failures trip the Lambda error alarm.
"""
import os

import boto3


def lambda_handler(event, context, client=None):
    client = client or boto3.client("bedrock-agent")
    response = client.start_ingestion_job(
        knowledgeBaseId=os.environ["KNOWLEDGE_BASE_ID"],
        dataSourceId=os.environ["DATA_SOURCE_ID"],
    )
    job_id = response["ingestionJob"]["ingestionJobId"]
    print(f"Started ingestion job {job_id}")
    return {"ingestionJobId": job_id}
