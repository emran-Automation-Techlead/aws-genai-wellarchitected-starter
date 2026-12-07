"""Starts a Bedrock Knowledge Base ingestion job whenever a document lands in S3.

Deployed by Terraform (see ../main.tf). Kept deliberately small: this is the
automatic-sync half of Operational Excellence — no human has to remember to
re-sync the knowledge base after uploading a document.
"""
import os

import boto3

bedrock_agent = boto3.client("bedrock-agent")

KNOWLEDGE_BASE_ID = os.environ["KNOWLEDGE_BASE_ID"]


def lambda_handler(event, context):
    data_source_id = os.environ.get("DATA_SOURCE_ID")
    response = bedrock_agent.start_ingestion_job(
        knowledgeBaseId=KNOWLEDGE_BASE_ID,
        dataSourceId=data_source_id,
    )
    return {
        "statusCode": 200,
        "ingestionJobId": response["ingestionJob"]["ingestionJobId"],
    }
