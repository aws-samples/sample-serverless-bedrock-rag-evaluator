output "bedrock_role_arn" {
  value = aws_iam_role.bedrock_evaluation_role.arn
}

output "evaluation_lambda_role_arn" {
  value = aws_iam_role.lambda_execution_role.arn
}

output "synthetic_lambda_role_arn" {
  value = aws_iam_role.synthetic_lambda_role.arn
}

output "step_functions_role_arn" {
  value = aws_iam_role.step_functions_role.arn
}

output "trigger_lambda_role_arn" {
  value = aws_iam_role.trigger_lambda_role.arn
}
