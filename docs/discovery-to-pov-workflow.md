# From discovery workshop to proof of value

A suggested way to use this repository in a customer engagement.

## 1. Discovery workshop

Walk through the [architecture](images/architecture.svg) and the
[Well-Architected mapping](well-architected-mapping.md). Find out which pillar matters
most and which constraints are real: data residency, who may see which documents,
expected question volume, and any existing search platform.

## 2. Early demonstration

Before a sandbox account exists, replace the sample documents in `OFFLINE_CORPUS` with
a few synthetic or non-sensitive ones and run offline mode. This shows the behaviour
(citations, refusal, redaction). It does not show model quality.

## 3. Sandbox deployment

Follow the deployment steps in the [README](../README.md#deploy-to-aws), upload a small
approved document set, and agree a list of test questions with expected answers.

## 4. Business case

Report what was measured: share of questions answered correctly with the right source,
share correctly refused, latency, and actual spend from AWS Cost Explorer.
