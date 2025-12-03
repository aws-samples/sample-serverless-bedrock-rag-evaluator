# Terraform Infrastructure

This directory contains the modular Terraform configuration for the Enhanced RAG Evaluation Pattern.

## Structure

```
terraform/
├── main.tf                    # Root module orchestration
├── variables.tf               # Input variables
├── outputs.tf                 # Output values
├── terraform.tfvars.example   # Example configuration
└── modules/
    ├── s3/                    # S3 bucket with CORS
    ├── iam/                   # All IAM roles and policies
    ├── lambda/                # Lambda functions
    └── step-functions/        # Step Functions state machine
```

## Quick Start

```bash
# 1. Navigate to terraform directory
cd terraform

# 2. Copy example configuration
cp terraform.tfvars.example terraform.tfvars

# 3. Edit with your values
nano terraform.tfvars

# 4. Initialize Terraform
terraform init

# 5. Review plan
terraform plan

# 6. Deploy
terraform apply
```

## Modules

### S3 Module
- Creates evaluation bucket
- Configures CORS for Bedrock
- Generates random suffix for unique naming

### IAM Module
- Bedrock evaluation role
- Lambda execution roles (evaluation + synthetic)
- Step Functions execution role
- All necessary policies

### Lambda Module
- Evaluation orchestrator function
- Synthetic data generator function (conditional)
- Automatic code packaging

### Step Functions Module
- State machine with conditional workflow
- Supports both synthetic and existing dataset modes

## Configuration

### Required Variables
- `knowledge_base_id` - Your Bedrock Knowledge Base ID

### Optional Variables
- `aws_region` - AWS region (default: us-east-1)
- `project_name` - Resource name prefix (default: rag-evaluation)
- `enable_synthetic_generation` - Enable synthetic feature (default: true)
- `synthetic_model` - Model for Q&A generation
- `evaluator_model` - Model for evaluation
- `generator_model` - Model for RAG generation
- `max_synthetic_chunks` - Processing limit (default: 20)

## Outputs

After deployment:
```bash
terraform output evaluation_bucket_name
terraform output step_functions_arn
terraform output lambda_function_name
terraform output synthetic_lambda_arn
```

## Features

✅ **Modular Design** - Clean separation of concerns
✅ **Conditional Resources** - Synthetic generation can be toggled
✅ **DRY Principle** - No code duplication
✅ **Easy Maintenance** - Update modules independently
✅ **Reusable** - Use modules in other projects

## Cleanup

```bash
terraform destroy
```

## Notes

- Lambda code is referenced from `../lambda/` directory
- Step Functions definitions from `../step_functions/` directory
- All resources are tagged with project name
- S3 bucket must be empty before destroy
