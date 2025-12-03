variable "project_name" {
  type = string
}

variable "step_functions_role_arn" {
  type = string
}

variable "evaluation_lambda_arn" {
  type = string
}

variable "synthetic_lambda_arn" {
  type = string
}

variable "kms_key_id" {
  description = "KMS key ARN for CloudWatch log encryption"
  type        = string
}
