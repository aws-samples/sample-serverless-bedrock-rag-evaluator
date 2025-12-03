variable "project_name" {
  type = string
}

variable "aws_region" {
  type = string
}

variable "bucket_arn" {
  type = string
}


variable "lambda_arns" {
  type = list(string)
}

variable "state_machine_arn" {
  type = string
}

variable "step_functions_log_group_arn" {
  type = string
}

variable "kms_key_arn" {
  description = "KMS key ARN for encryption"
  type        = string
}
