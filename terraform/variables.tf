variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name prefix for all resources"
  type        = string
  default     = "rag-evaluation"
}

variable "knowledge_base_id" {
  description = "Amazon Bedrock Knowledge Base ID"
  type        = string
}

variable "evaluator_model" {
  description = "Model to use for evaluation"
  type        = string
  default     = "mistral.mistral-large-2402-v1:0"
}

variable "generator_model" {
  description = "Model to use for generation"
  type        = string
  default     = "anthropic.claude-3-sonnet-20240229-v1:0"
}

variable "evaluation_metrics" {
  description = "List of evaluation metrics to use"
  type        = list(string)
  default = [
    "Builtin.Correctness",
    "Builtin.Completeness",
    "Builtin.Helpfulness",
    "Builtin.Faithfulness"
  ]
}


variable "synthetic_model" {
  description = "Model to use for synthetic data generation"
  type        = string
  default     = "meta.llama3-70b-instruct-v1:0"
}

variable "max_synthetic_chunks" {
  description = "Maximum number of chunks to process for synthetic data"
  type        = number
  default     = 20
}

variable "opensearch_collection_name" {
  description = "OpenSearch Serverless collection name for Knowledge Base"
  type        = string
}
