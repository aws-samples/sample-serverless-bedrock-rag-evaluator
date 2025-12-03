FROM public.ecr.aws/lambda/python:3.11

# Copy requirements and install dependencies
COPY synthetic_data_generator_requirements.txt ${LAMBDA_TASK_ROOT}/
RUN pip install --no-cache-dir -r synthetic_data_generator_requirements.txt

# Copy Lambda function code with standard name
COPY synthetic_data_generator.py ${LAMBDA_TASK_ROOT}/lambda_function.py

# Note: Running as root user is required for AWS Lambda containers
# The Lambda runtime manages the execution environment and requires root permissions
# to write to /tmp and manage the container lifecycle. This is by design for Lambda.
# Checkov CKV_DOCKER_3 is a false positive for Lambda containers.

# Note: HEALTHCHECK is not applicable for Lambda containers
# Lambda manages container lifecycle and has its own health checks.
# Checkov CKV_DOCKER_2 is not relevant for Lambda use case.

# Lambda will automatically use lambda_function.lambda_handler
CMD ["lambda_function.lambda_handler"]
