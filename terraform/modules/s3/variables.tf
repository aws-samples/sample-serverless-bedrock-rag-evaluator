variable "project_name" {
  description = "Name prefix for resources"
  type        = string
}

variable "enable_lifecycle_policy" {
  description = "Enable lifecycle policy to delete objects after 1 year"
  type        = bool
  default     = true
}

variable "kms_key_id" {
  description = "KMS key ID for S3 encryption"
  type        = string
}

