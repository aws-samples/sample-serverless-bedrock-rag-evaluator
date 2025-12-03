output "state_machine_arn" {
  value = aws_sfn_state_machine.rag_evaluation_pipeline.arn
}

output "log_group_arn" {
  value = aws_cloudwatch_log_group.step_functions_logs.arn
}
