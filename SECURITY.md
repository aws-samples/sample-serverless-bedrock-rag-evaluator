# Security Policy

## Reporting Vulnerabilities

If you discover a security vulnerability in this pattern, please report it by emailing aws-security@amazon.com. Please do not report security vulnerabilities through public GitHub issues.

When reporting, please include:
- Description of the vulnerability
- Steps to reproduce
- Potential impact
- Suggested remediation (if any)

## Security Best Practices

This pattern is designed as a reference implementation for RAG evaluation using Amazon Bedrock. When deploying to production, consider the following security enhancements:

### Deployment Security

#### 1. Lambda VPC Configuration
**When to use**: If your deployment requires access to private resources (RDS, private APIs, etc.)

```hcl
vpc_config {
  subnet_ids         = var.private_subnet_ids
  security_group_ids = var.lambda_security_group_ids
}
```

**Note**: VPC configuration requires NAT Gateway for Lambda to access Bedrock and other AWS services, which adds ~$32/month in costs.

#### 2. Lambda Code Signing
**When to use**: Production environments requiring code integrity verification

```hcl
# Create signing profile
resource "aws_signer_signing_profile" "lambda" {
  platform_id = "AWSLambda-SHA384-ECDSA"
}

# Add to Lambda function
code_signing_config_arn = aws_lambda_code_signing_config.this.arn
```

#### 3. S3 Access Logging
**Status**: ✅ Enabled in this pattern  
**Configuration**: Logs are stored in a separate bucket with 90-day retention

The pattern includes S3 access logging for audit trails. Logs are automatically deleted after 90 days to manage costs.

### Operational Security

#### Monitoring and Alerting
Set up CloudWatch alarms for:
- Lambda function errors and throttles
- Step Functions execution failures
- SQS dead-letter queue message count
- Bedrock API throttling or errors

Example alarm:
```hcl
resource "aws_cloudwatch_metric_alarm" "lambda_errors" {
  alarm_name          = "${var.project_name}-lambda-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = "300"
  statistic           = "Sum"
  threshold           = "5"
  alarm_description   = "Alert on Lambda function errors"
  
  dimensions = {
    FunctionName = aws_lambda_function.evaluation_orchestrator.function_name
  }
}
```

#### Secrets Management
For production deployments, consider using AWS Secrets Manager for:
- Model ARNs and configuration
- API keys (if integrating with external services)
- Database credentials (if applicable)

#### IAM Best Practices
The pattern implements least-privilege IAM policies. When extending:
- Avoid wildcard (*) permissions where possible
- Use resource-based policies for cross-account access
- Implement IAM conditions for additional constraints
- Regularly review and audit IAM policies

### Network Security

#### Default Configuration
- Lambda functions run outside VPC (appropriate for AWS service-only access)
- All communication with AWS services uses TLS
- S3 buckets have public access blocked

#### VPC Considerations
If deploying Lambda in VPC:
- Use private subnets with NAT Gateway for internet access
- Configure security groups to allow only required traffic
- Ensure VPC endpoints for AWS services (S3, Bedrock, Step Functions) to avoid NAT costs

### Data Security

#### Encryption
- **At Rest**: S3 uses KMS encryption with customer-managed keys
- **In Transit**: All AWS service communications use TLS 1.2+
- **Lambda Environment Variables**: Encrypted with KMS

#### Data Retention
- Default lifecycle policy: 365 days for evaluation data
- Access logs: 90 days
- Adjust based on compliance requirements
- Consider S3 Intelligent-Tiering for cost optimization

#### Sensitive Data
This pattern processes evaluation data which may contain:
- Customer queries
- Model responses
- Evaluation metrics

**Recommendations**:
- Classify data according to your organization's data classification policy
- Implement appropriate access controls
- Consider data residency requirements
- Enable S3 Object Lock if immutability is required



## Known Security Considerations

### Accepted Design Decisions

#### 1. Lambda Functions Not in VPC
**Decision**: Lambda functions run outside VPC  
**Rationale**: Pattern only accesses AWS managed services (Bedrock, S3, Step Functions). VPC would add complexity and cost without security benefit.  
**When to change**: If you need to access private resources (RDS, private APIs)

#### 2. No Lambda Code Signing
**Decision**: Code signing not enabled by default  
**Rationale**: Appropriate for sample code; adds operational complexity  
**When to change**: Production deployments requiring code integrity verification

#### 3. Bedrock Model Invocation Uses Wildcard Resource
**Decision**: `bedrock:InvokeModel` permission uses `Resource: "*"`  
**Rationale**: AWS Bedrock API design requires wildcard for model invocation  
**Mitigation**: IAM policy limits to specific actions; consider using Bedrock Guardrails for content filtering

#### 4. Step Functions Logging Permissions
**Decision**: Step Functions role has `logs:PutResourcePolicy` with wildcard  
**Rationale**: Required by AWS Step Functions service for CloudWatch Logs integration  
**Mitigation**: Permission is for service role only, not user-facing

### Production Recommendations

#### High Priority
1. ✅ Enable S3 access logging (included in this pattern)
2. ✅ Implement CloudWatch alarms for failures
3. ✅ Set up AWS CloudTrail for API audit logging
4. ✅ Review and adjust Lambda timeout and memory settings for your workload

#### Medium Priority
1. Consider Lambda code signing for production
2. Implement AWS Config rules for compliance monitoring
3. Set up AWS Security Hub for centralized security findings
4. Enable AWS GuardDuty for threat detection

#### Low Priority (Based on Requirements)
1. VPC configuration if accessing private resources
2. Cross-region replication for disaster recovery
3. S3 Object Lock for immutability requirements
4. AWS PrivateLink for service endpoints

## Architecture Security

### Threat Model

**Assets**:
- Evaluation datasets (S3)
- Model responses (S3)
- Evaluation results (S3)
- Lambda function code
- IAM credentials

**Threats Mitigated**:
- ✅ Unauthorized data access (IAM policies, S3 encryption, public access block)
- ✅ Data tampering (S3 versioning, KMS encryption)
- ✅ Service disruption (Lambda reserved concurrency, DLQ for failures)
- ✅ Credential exposure (IAM roles, no hardcoded secrets)

**Threats Requiring User Implementation**:
- ⚠️ Insider threats (implement CloudTrail, access logging, monitoring)
- ⚠️ Compliance violations (implement controls based on your requirements)
- ⚠️ Cost overruns (implement budget alerts, Lambda concurrency limits)

### Security Boundaries

1. **AWS Account Boundary**: All resources within single AWS account
2. **IAM Boundary**: Separate roles for each component with least privilege
3. **Encryption Boundary**: KMS-encrypted data at rest, TLS in transit
4. **Network Boundary**: No VPC by default; S3 public access blocked

## Security Testing

### Automated Scanning
This repository includes:
- Pre-commit hooks for security checks
- GitLab CI/CD pipeline with ASH (Automated Security Helper)
- Checkov for Terraform security scanning
- Semgrep for code security analysis

### Manual Testing Recommendations
Before production deployment:
1. Review IAM policies with AWS IAM Access Analyzer
2. Test Lambda functions with sample data
3. Verify S3 bucket policies and access controls
4. Test failure scenarios (DLQ, error handling)
5. Validate encryption at rest and in transit

## Updates and Maintenance

### Dependency Management
- Lambda runtime: Python 3.11 (update as AWS releases new versions)
- Terraform AWS provider: Keep updated for latest security features
- Lambda dependencies: Review `requirements.txt` for vulnerabilities

### Security Patches
- Monitor AWS Security Bulletins
- Subscribe to AWS service health notifications
- Review and apply Terraform provider updates
- Update Lambda base images regularly

## Additional Resources

- [AWS Security Best Practices](https://aws.amazon.com/architecture/security-identity-compliance/)
- [Amazon Bedrock Security](https://docs.aws.amazon.com/bedrock/latest/userguide/security.html)
- [AWS Lambda Security](https://docs.aws.amazon.com/lambda/latest/dg/lambda-security.html)
- [Amazon S3 Security Best Practices](https://docs.aws.amazon.com/AmazonS3/latest/userguide/security-best-practices.html)
- [AWS Well-Architected Framework - Security Pillar](https://docs.aws.amazon.com/wellarchitected/latest/security-pillar/welcome.html)

---

