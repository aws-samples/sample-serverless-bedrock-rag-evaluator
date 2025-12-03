# ECR Repository for Synthetic Lambda Container
resource "aws_ecr_repository" "synthetic_lambda" {
  name                 = "${var.project_name}-synthetic-lambda"
  image_tag_mutability = "IMMUTABLE"

  encryption_configuration {
    encryption_type = "KMS"
    kms_key         = var.kms_key_arn
  }

  image_scanning_configuration {
    scan_on_push = true
  }

  lifecycle {
    prevent_destroy = false
  }
}

# ECR Lifecycle Policy to keep only recent images
resource "aws_ecr_lifecycle_policy" "synthetic_lambda" {
  repository = aws_ecr_repository.synthetic_lambda.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep last 3 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 3
      }
      action = {
        type = "expire"
      }
    }]
  })
}

# Build and push Docker image
resource "null_resource" "build_and_push_synthetic_lambda" {
  depends_on = [aws_ecr_repository.synthetic_lambda]

  triggers = {
    # Rebuild when Lambda code or requirements change
    lambda_code  = filemd5("${path.root}/../lambda/synthetic_data_generator.py")
    requirements = filemd5("${path.root}/../lambda/synthetic_data_generator_requirements.txt")
    dockerfile   = filemd5("${path.root}/../lambda/synthetic_data_generator.Dockerfile")

  }

  provisioner "local-exec" {
    command = <<-EOT
      set -e  # Exit on any error
      
      # Get AWS account ID and region
      AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
      AWS_REGION=${var.aws_region}
      IMAGE_TAG=$(date +%Y%m%d-%H%M%S)
      
      echo "Logging into ECR..."
      # Login to ECR
      aws ecr get-login-password --region $AWS_REGION | finch login --username AWS --password-stdin $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com
      
      echo "Building image with tag: $IMAGE_TAG"
      # Build and push image
      finch build --platform linux/amd64 -f ${path.root}/../lambda/synthetic_data_generator.Dockerfile -t ${aws_ecr_repository.synthetic_lambda.repository_url}:$IMAGE_TAG ${path.root}/../lambda
      
      echo "Pushing image..."
      finch push ${aws_ecr_repository.synthetic_lambda.repository_url}:$IMAGE_TAG
      
      echo "Image pushed successfully with tag: $IMAGE_TAG"
    EOT
  }
}

# Read the image tag


output "synthetic_lambda_ecr_url" {
  value = aws_ecr_repository.synthetic_lambda.repository_url
}
