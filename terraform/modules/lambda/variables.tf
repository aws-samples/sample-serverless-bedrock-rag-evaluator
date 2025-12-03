variable "project_name" {
  type = string
}

variable "aws_region" {
  type = string
}

variable "bucket_name" {
  type = string
}

variable "bedrock_role_arn" {
  type = string
}

variable "evaluation_lambda_role_arn" {
  type = string
}

variable "synthetic_lambda_role_arn" {
  type = string
}

variable "trigger_lambda_role_arn" {
  type = string
}

variable "state_machine_arn" {
  type = string
}

variable "knowledge_base_id" {
  type = string
}

variable "evaluator_model" {
  type = string
}

variable "generator_model" {
  type = string
}

variable "evaluation_metrics" {
  type = list(string)
}

variable "lambda_reserved_concurrent_executions" {
  description = "Reserved concurrent executions for Lambda functions (-1 for unreserved)"
  type        = number
  default     = 10
}

variable "enable_dlq" {
  description = "Enable Dead Letter Queue for Lambda functions"
  type        = bool
  default     = true
}

variable "kms_key_arn" {
  description = "KMS key ARN for Lambda environment variable encryption"
  type        = string
}

