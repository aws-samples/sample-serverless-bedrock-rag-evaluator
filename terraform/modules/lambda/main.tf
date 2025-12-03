# Evaluation Orchestrator Lambda
data "archive_file" "evaluation_lambda_zip" {
  type        = "zip"
  output_path = "${path.module}/evaluation_orchestrator.zip"
  source {
    content = templatefile("${path.root}/../lambda/evaluation_orchestrator.py", {
      bucket_name = var.bucket_name
      role_arn    = var.bedrock_role_arn
    })
    filename = "lambda_function.py"
  }
}

# DLQ for Evaluation Lambda
resource "aws_sqs_queue" "evaluation_lambda_dlq" {
  count                     = var.enable_dlq ? 1 : 0
  name                      = "${var.project_name}-evaluation-lambda-dlq"
  message_retention_seconds = 1209600 # 14 days
  sqs_managed_sse_enabled   = true
}

resource "aws_lambda_function" "evaluation_orchestrator" {
  filename      = data.archive_file.evaluation_lambda_zip.output_path
  function_name = "${var.project_name}-evaluation-orchestrator"
  role          = var.evaluation_lambda_role_arn
  handler       = "lambda_function.lambda_handler"
  runtime       = "python3.11"
  timeout       = 300

  reserved_concurrent_executions = var.lambda_reserved_concurrent_executions

  tracing_config {
    mode = "Active"
  }

  dynamic "dead_letter_config" {
    for_each = var.enable_dlq ? [1] : []
    content {
      target_arn = aws_sqs_queue.evaluation_lambda_dlq[0].arn
    }
  }

  source_code_hash = data.archive_file.evaluation_lambda_zip.output_base64sha256
}

# Synthetic Data Generator Lambda (Container-based)
data "aws_ecr_image" "synthetic_lambda_image" {
  depends_on      = [null_resource.build_and_push_synthetic_lambda]
  repository_name = aws_ecr_repository.synthetic_lambda.name
  most_recent     = true
}

# DLQ for Synthetic Lambda
resource "aws_sqs_queue" "synthetic_lambda_dlq" {
  count                     = var.enable_dlq ? 1 : 0
  name                      = "${var.project_name}-synthetic-lambda-dlq"
  message_retention_seconds = 1209600 # 14 days
  sqs_managed_sse_enabled   = true
}

resource "aws_lambda_function" "synthetic_data_generator" {
  depends_on = [null_resource.build_and_push_synthetic_lambda]

  function_name = "${var.project_name}-synthetic-data-generator"
  role          = var.synthetic_lambda_role_arn

  package_type  = "Image"
  image_uri     = "${aws_ecr_repository.synthetic_lambda.repository_url}@${data.aws_ecr_image.synthetic_lambda_image.image_digest}"
  architectures = ["x86_64"]

  timeout     = 900
  memory_size = 1024

  reserved_concurrent_executions = var.lambda_reserved_concurrent_executions

  tracing_config {
    mode = "Active"
  }

  kms_key_arn = var.kms_key_arn

  dynamic "dead_letter_config" {
    for_each = var.enable_dlq ? [1] : []
    content {
      target_arn = aws_sqs_queue.synthetic_lambda_dlq[0].arn
    }
  }

  environment {
    variables = {
      BUCKET_NAME = var.bucket_name
    }
  }
}

# Trigger Lambda
data "archive_file" "trigger_lambda_zip" {
  type        = "zip"
  output_path = "${path.module}/trigger_lambda.zip"
  source {
    content  = file("${path.root}/../lambda/trigger_lambda.py")
    filename = "lambda_function.py"
  }
}

# DLQ for Trigger Lambda
resource "aws_sqs_queue" "trigger_lambda_dlq" {
  count                     = var.enable_dlq ? 1 : 0
  name                      = "${var.project_name}-trigger-lambda-dlq"
  message_retention_seconds = 1209600 # 14 days
  sqs_managed_sse_enabled   = true
}

resource "aws_lambda_function" "trigger_lambda" {
  filename      = data.archive_file.trigger_lambda_zip.output_path
  function_name = "${var.project_name}-trigger-lambda"
  role          = var.trigger_lambda_role_arn
  handler       = "lambda_function.lambda_handler"
  runtime       = "python3.11"
  timeout       = 60

  reserved_concurrent_executions = var.lambda_reserved_concurrent_executions

  tracing_config {
    mode = "Active"
  }

  kms_key_arn = var.kms_key_arn

  dynamic "dead_letter_config" {
    for_each = var.enable_dlq ? [1] : []
    content {
      target_arn = aws_sqs_queue.trigger_lambda_dlq[0].arn
    }
  }

  environment {
    variables = {
      STATE_MACHINE_ARN  = var.state_machine_arn
      KNOWLEDGE_BASE_ID  = var.knowledge_base_id
      EVALUATOR_MODEL    = var.evaluator_model
      GENERATOR_MODEL    = var.generator_model
      BUCKET_NAME        = var.bucket_name
      EVALUATION_METRICS = jsonencode(var.evaluation_metrics)
    }
  }

  source_code_hash = data.archive_file.trigger_lambda_zip.output_base64sha256
}
