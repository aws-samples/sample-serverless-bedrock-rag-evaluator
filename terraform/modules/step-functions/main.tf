resource "aws_sfn_state_machine" "rag_evaluation_pipeline" {
  name     = "${var.project_name}-rag-evaluation-pipeline"
  role_arn = var.step_functions_role_arn

  definition = templatefile(
    "${path.root}/../step_functions/state_machine.json",
    {
      lambda_function_arn  = var.evaluation_lambda_arn
      synthetic_lambda_arn = var.synthetic_lambda_arn
    }
  )

  tracing_configuration {
    enabled = true
  }

  logging_configuration {
    log_destination        = "${aws_cloudwatch_log_group.step_functions_logs.arn}:*"
    include_execution_data = true
    level                  = "ALL"
  }
}

resource "aws_cloudwatch_log_group" "step_functions_logs" {
  name              = "/aws/vendedlogs/states/${var.project_name}-rag-evaluation-pipeline"
  retention_in_days = 365
  kms_key_id        = var.kms_key_id
}
