terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# KMS Module
module "kms" {
  source       = "./modules/kms"
  project_name = var.project_name
  aws_region   = var.aws_region
}

# S3 Module
module "s3" {
  source       = "./modules/s3"
  project_name = var.project_name
  kms_key_id   = module.kms.key_id
}

# IAM Module (needs Lambda ARNs, so we create a placeholder first)
module "iam" {
  source                       = "./modules/iam"
  project_name                 = var.project_name
  aws_region                   = var.aws_region
  bucket_arn                   = module.s3.bucket_arn
  state_machine_arn            = module.step_functions.state_machine_arn
  step_functions_log_group_arn = module.step_functions.log_group_arn
  kms_key_arn                  = module.kms.key_arn
  lambda_arns = [
    module.lambda.evaluation_lambda_arn,
    module.lambda.synthetic_lambda_arn
  ]
}

# Lambda Module
module "lambda" {
  source                     = "./modules/lambda"
  project_name               = var.project_name
  aws_region                 = var.aws_region
  bucket_name                = module.s3.bucket_name
  bedrock_role_arn           = module.iam.bedrock_role_arn
  evaluation_lambda_role_arn = module.iam.evaluation_lambda_role_arn
  synthetic_lambda_role_arn  = module.iam.synthetic_lambda_role_arn
  trigger_lambda_role_arn    = module.iam.trigger_lambda_role_arn
  state_machine_arn          = module.step_functions.state_machine_arn
  knowledge_base_id          = var.knowledge_base_id
  evaluator_model            = var.evaluator_model
  generator_model            = var.generator_model
  evaluation_metrics         = var.evaluation_metrics
  kms_key_arn                = module.kms.key_arn
}

# Step Functions Module
module "step_functions" {
  source                  = "./modules/step-functions"
  project_name            = var.project_name
  step_functions_role_arn = module.iam.step_functions_role_arn
  evaluation_lambda_arn   = module.lambda.evaluation_lambda_arn
  synthetic_lambda_arn    = module.lambda.synthetic_lambda_arn
  kms_key_id              = module.kms.key_arn
}

# EventBridge Rule for PDF uploads (synthetic mode)
resource "aws_cloudwatch_event_rule" "s3_pdf_upload" {
  name        = "${var.project_name}-s3-pdf-upload"
  description = "Trigger evaluation when PDF is uploaded"

  event_pattern = jsonencode({
    source      = ["aws.s3"]
    detail-type = ["Object Created"]
    detail = {
      bucket = {
        name = [module.s3.bucket_name]
      }
      object = {
        key = [{
          prefix = "pdfs/"
        }]
      }
    }
  })
}

resource "aws_cloudwatch_event_target" "trigger_lambda_pdf" {
  rule      = aws_cloudwatch_event_rule.s3_pdf_upload.name
  target_id = "TriggerLambdaPDF"
  arn       = module.lambda.trigger_lambda_arn
}

# EventBridge Rule for dataset uploads (evaluation mode)
resource "aws_cloudwatch_event_rule" "s3_dataset_upload" {
  name        = "${var.project_name}-s3-dataset-upload"
  description = "Trigger evaluation when dataset is uploaded"

  event_pattern = jsonencode({
    source      = ["aws.s3"]
    detail-type = ["Object Created"]
    detail = {
      bucket = {
        name = [module.s3.bucket_name]
      }
      object = {
        key = [{
          prefix = "evaluation_data/"
        }]
      }
    }
  })
}

resource "aws_cloudwatch_event_target" "trigger_lambda_dataset" {
  rule      = aws_cloudwatch_event_rule.s3_dataset_upload.name
  target_id = "TriggerLambdaDataset"
  arn       = module.lambda.trigger_lambda_arn
}

# Lambda Permission for EventBridge
resource "aws_lambda_permission" "allow_eventbridge" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = module.lambda.trigger_lambda_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.s3_pdf_upload.arn
}

resource "aws_lambda_permission" "allow_eventbridge_dataset" {
  statement_id  = "AllowExecutionFromEventBridgeDataset"
  action        = "lambda:InvokeFunction"
  function_name = module.lambda.trigger_lambda_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.s3_dataset_upload.arn
}

# OpenSearch Serverless Access Policy for Bedrock Evaluation Role
resource "aws_opensearchserverless_access_policy" "bedrock_evaluation" {
  name        = "${var.project_name}-evaluation-access"
  type        = "data"
  description = "Access policy for Bedrock evaluation role to Knowledge Base collection"

  policy = jsonencode([
    {
      Rules = [
        {
          ResourceType = "collection"
          Resource = [
            "collection/${var.opensearch_collection_name}"
          ]
          Permission = [
            "aoss:DescribeCollectionItems",
            "aoss:CreateCollectionItems",
            "aoss:UpdateCollectionItems"
          ]
        },
        {
          ResourceType = "index"
          Resource = [
            "index/${var.opensearch_collection_name}/*"
          ]
          Permission = [
            "aoss:UpdateIndex",
            "aoss:DescribeIndex",
            "aoss:ReadDocument",
            "aoss:WriteDocument",
            "aoss:CreateIndex"
          ]
        }
      ]
      Principal = [
        module.iam.bedrock_role_arn
      ]
    }
  ])
}
