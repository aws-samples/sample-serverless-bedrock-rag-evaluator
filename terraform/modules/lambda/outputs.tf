output "evaluation_lambda_arn" {
  value = aws_lambda_function.evaluation_orchestrator.arn
}

output "evaluation_lambda_name" {
  value = aws_lambda_function.evaluation_orchestrator.function_name
}

output "synthetic_lambda_arn" {
  value = aws_lambda_function.synthetic_data_generator.arn
}

output "trigger_lambda_arn" {
  value = aws_lambda_function.trigger_lambda.arn
}

output "trigger_lambda_name" {
  value = aws_lambda_function.trigger_lambda.function_name
}
