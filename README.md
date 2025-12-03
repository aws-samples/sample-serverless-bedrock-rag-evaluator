# RAG Evaluation Pattern with Amazon Bedrock

An automated, event-driven system for evaluating Retrieval-Augmented Generation (RAG) applications using Amazon Bedrock. This pattern generates synthetic test datasets from PDF documents and runs comprehensive evaluations using Bedrock's built-in metrics to validate RAG application performance before production deployment.

## Overview

This project provides a complete infrastructure-as-code solution for:
- **Synthetic Data Generation**: Automatically create question-answer pairs from PDF documents using Bedrock foundation models
- **RAG Evaluation**: Assess RAG application quality using multiple evaluation metrics (Correctness, Completeness, Helpfulness, Faithfulness)
- **Event-Driven Architecture**: Trigger evaluations automatically when documents are uploaded to S3
- **Dual Operation Modes**: Run synthetic data generation + evaluation, or evaluation-only with pre-existing datasets

## Architecture

![Architecture Diagram](Architecture_diagram.png)

The system uses an event-driven architecture orchestrated by AWS Step Functions:

1. **Upload PDF** → S3 bucket triggers EventBridge rule
2. **EventBridge** → Invokes Trigger Lambda to start Step Functions execution
3. **Step Functions** → Orchestrates workflow based on operation mode:
   - **Synthetic Mode**: Generates synthetic Q&A pairs → Runs evaluation job
   - **Evaluation Mode**: Directly runs evaluation job with existing dataset
4. **Results** → Stored in S3 with CloudWatch monitoring and SQS dead-letter queue for failures

### Key Components

- **Amazon Bedrock**: Foundation models for synthetic data generation, answer generation, and evaluation
- **AWS Lambda**: Three functions (Trigger, Synthetic Data Generator, Evaluation Orchestrator)
- **AWS Step Functions**: Workflow orchestration with conditional logic
- **Amazon S3**: Storage for PDFs, datasets, and evaluation results
- **Amazon EventBridge**: Event-driven triggers
- **Amazon SQS**: Dead-letter queue for failed executions
- **Amazon CloudWatch**: Logging and monitoring
- **Amazon ECR**: Container registry for Lambda functions

## Foundation Models

The pattern uses three Bedrock foundation models optimized for specific tasks:

| Model | Purpose | Configurable |
|-------|---------|--------------|
| **Meta Llama 3 70B Instruct** | Synthetic data generation from PDF chunks | Yes |
| **Anthropic Claude 3 Sonnet** | Answer generation for RAG evaluation | Yes |
| **Mistral Large** | Evaluation and scoring | Yes |

Model selections are configurable through Terraform variables and can be adapted for other Bedrock foundation models with appropriate prompt modifications.

## Prerequisites

- **AWS Account** with appropriate permissions
- **Amazon Bedrock Knowledge Base** (pre-configured with your data)
- **Model Access**: Enable access to Mistral Large, Claude 3 Sonnet, and Llama 3 70B in Bedrock console
- **AWS CLI** configured with credentials
- **Terraform** >= 1.0
- **Docker or Finch** for building Lambda container images
- **Python 3.11** for local development/testing

## Quick Start

### 1. Clone and Configure

```bash
git clone <repository-url>
cd <project-directory>
```

### 2. Set Terraform Variables

Copy the example configuration and customize it:

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

Edit `terraform/terraform.tfvars`:

```hcl
aws_region                  = "us-east-1"
project_name                = "rag-evaluation"
knowledge_base_id           = "YOUR_KNOWLEDGE_BASE_ID"
opensearch_collection_name  = "YOUR_OPENSEARCH_COLLECTION_NAME"
evaluator_model             = "mistral.mistral-large-2402-v1:0"
generator_model             = "anthropic.claude-3-sonnet-20240229-v1:0"
synthetic_model             = "meta.llama3-70b-instruct-v1:0"
max_synthetic_chunks        = 20

evaluation_metrics = [
  "Builtin.Correctness",
  "Builtin.Completeness",
  "Builtin.Helpfulness",
  "Builtin.Faithfulness"
]
```

**To find your OpenSearch collection name:**

```bash
# Get collection ID from Knowledge Base
COLLECTION_ID=$(aws bedrock-agent get-knowledge-base \
  --knowledge-base-id YOUR_KB_ID \
  --query 'knowledgeBase.storageConfiguration.opensearchServerlessConfiguration.collectionArn' \
  --output text | awk -F'/' '{print $NF}')

# Get collection name
aws opensearchserverless batch-get-collection \
  --ids $COLLECTION_ID \
  --query 'collectionDetails[0].name' \
  --output text
```

### 3. Deploy Infrastructure

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

### 4. Run Evaluation

Upload a PDF to trigger the workflow:

```bash
aws s3 cp your-document.pdf s3://<bucket-name>/pdfs/
```

Monitor execution:

```bash
aws stepfunctions list-executions --state-machine-arn <arn> --max-results 5
```

Download results:

```bash
aws s3 cp s3://<bucket-name>/results/evaluation-<id>/ . --recursive
```

## Project Structure

```
.
├── lambda/                          # Lambda function code
│   ├── trigger_lambda.py           # EventBridge trigger handler
│   ├── synthetic_data_generator.py # Synthetic Q&A generation
│   ├── evaluation_orchestrator.py  # Bedrock evaluation job manager
│   └── synthetic_data_generator.Dockerfile
├── terraform/                       # Infrastructure as Code
│   ├── main.tf                     # Root module
│   ├── variables.tf                # Input variables
│   ├── outputs.tf                  # Output values
│   ├── terraform.tfvars            # Variable values (customize this)
│   └── modules/                    # Terraform modules
│       ├── lambda/                 # Lambda resources
│       ├── s3/                     # S3 buckets
│       ├── step-functions/         # Step Functions state machine
│       └── iam/                    # IAM roles and policies
├── step_functions/
│   └── state_machine.json          # Step Functions definition
└── README.md                        # This file
```

## Operation Modes

### Synthetic Mode
Generates synthetic Q&A pairs from uploaded PDFs, then runs evaluation:
- Upload PDF to `s3://<bucket>/pdfs/`
- System extracts text chunks
- Llama 3 70B generates question-answer pairs
- Claude 3 Sonnet generates RAG responses
- Mistral Large evaluates quality

### Evaluation-Only Mode
Runs evaluation on pre-existing datasets:
- Upload JSONL dataset to `s3://<bucket>/datasets/`
- System directly runs evaluation job
- Results stored in `s3://<bucket>/results/`


## Monitoring and Troubleshooting

### View Logs
```bash
aws logs tail /aws/lambda/<function-name> --follow
```

### Check Dead-Letter Queue
```bash
aws sqs receive-message --queue-url <dlq-url> --max-number-of-messages 10
```

### List Evaluation Jobs
```bash
aws bedrock-agent list-evaluation-jobs --max-results 10
```

## Limitations

- **Model Availability**: Requires access to specific Bedrock models in your region
- **Synthetic Data Processing**: Processes one PDF at a time
- **Evaluation Duration**: Jobs typically take 10-30 minutes depending on dataset size
- **PDF Format**: Only PDF documents are supported for synthetic data generation
- **Regional Deployment**: Deploy in regions where all required Bedrock models are available
- **Knowledge Base Requirement**: Must have a pre-configured Bedrock Knowledge Base

## Cleanup

To remove all deployed resources:

```bash
cd terraform
terraform destroy
```

**Note**: Manually delete S3 bucket contents before running destroy if buckets are not empty.

## Security Best Practices

- IAM roles follow least-privilege principle
- S3 buckets have encryption enabled
- Lambda functions run with minimal required permissions
- CloudWatch logs retain execution history for troubleshooting
- Dead-letter queue captures failed executions for analysis

## Cost Considerations

Primary costs include:
- Bedrock model invocations (pay-per-use)
- Lambda execution time
- S3 storage
- Step Functions state transitions
- CloudWatch logs storage

Use AWS Cost Explorer to monitor actual costs based on your usage patterns.



## License

This project is licensed under the MIT-0 License. See LICENSE file for details.

## Additional Resources

- [Amazon Bedrock Documentation](https://docs.aws.amazon.com/bedrock/)
- [AWS Step Functions Developer Guide](https://docs.aws.amazon.com/step-functions/)
- [Terraform AWS Provider Documentation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [RAG Evaluation Best Practices](https://docs.aws.amazon.com/bedrock/latest/userguide/model-evaluation.html)
