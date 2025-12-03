output "evaluation_bucket_name" {
  description = "Name of the S3 bucket for evaluation data"
  value       = module.s3.bucket_name
}

output "step_functions_arn" {
  description = "ARN of the Step Functions state machine"
  value       = module.step_functions.state_machine_arn
}

output "lambda_function_name" {
  description = "Name of the evaluation Lambda function"
  value       = module.lambda.evaluation_lambda_name
}

output "bedrock_evaluation_role_arn" {
  description = "ARN of the Bedrock evaluation IAM role"
  value       = module.iam.bedrock_role_arn
}

output "synthetic_lambda_arn" {
  description = "ARN of the synthetic data generator Lambda"
  value       = module.lambda.synthetic_lambda_arn
}

