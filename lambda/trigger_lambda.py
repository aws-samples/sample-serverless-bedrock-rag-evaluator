import json
import boto3
import os
from urllib.parse import unquote_plus

stepfunctions = boto3.client('stepfunctions')

STATE_MACHINE_ARN = os.environ['STATE_MACHINE_ARN']
KNOWLEDGE_BASE_ID = os.environ['KNOWLEDGE_BASE_ID']
EVALUATOR_MODEL = os.environ['EVALUATOR_MODEL']
GENERATOR_MODEL = os.environ['GENERATOR_MODEL']
BUCKET_NAME = os.environ['BUCKET_NAME']
EVALUATION_METRICS = json.loads(os.environ['EVALUATION_METRICS'])

def lambda_handler(event, context):
    """
    Triggered by S3 events via EventBridge.
    Determines mode based on S3 prefix and starts Step Functions execution.
    """
    
    # Extract S3 event details
    detail = event['detail']
    bucket = detail['bucket']['name']
    key = unquote_plus(detail['object']['key'])
    request_id = detail['request-id']
    
    print(f"S3 Event: bucket={bucket}, key={key}, request_id={request_id}")
    
    # Determine mode based on S3 prefix
    if key.startswith('pdfs/'):
        mode = 'synthetic'
        execution_input = {
            "mode": mode,
            "source_bucket": bucket,
            "source_prefix": "pdfs/",
            "output_bucket": bucket,
            "knowledge_base_id": KNOWLEDGE_BASE_ID,
            "output_path": f"s3://{bucket}/results/synthetic-{request_id}/",
            "evaluation_type": "retrieve_and_generate",
            "evaluator_model": EVALUATOR_MODEL,
            "generator_model": GENERATOR_MODEL,
            "synthetic_model_id": "meta.llama3-70b-instruct-v1:0",
            "max_chunks": 20,
            "schema_type": "bedrock",
            "metrics": EVALUATION_METRICS,
            "num_results": 5,
            "search_type": "HYBRID"
        }
    elif key.startswith('evaluation_data/'):
        mode = 'evaluation'
        execution_input = {
            "mode": mode,
            "knowledge_base_id": KNOWLEDGE_BASE_ID,
            "input_data_uri": f"s3://{bucket}/{key}",
            "output_path": f"s3://{bucket}/results/evaluation-{request_id}/",
            "evaluation_type": "retrieve_and_generate",
            "evaluator_model": EVALUATOR_MODEL,
            "generator_model": GENERATOR_MODEL,
            "metrics": EVALUATION_METRICS,
            "num_results": 5,
            "search_type": "HYBRID"
        }
    else:
        print(f"Ignoring file with unsupported prefix: {key}")
        return {
            'statusCode': 200,
            'body': json.dumps('File prefix not supported for evaluation')
        }
    
    # Start Step Functions execution
    execution_name = f"{mode}-{request_id}"
    
    try:
        response = stepfunctions.start_execution(
            stateMachineArn=STATE_MACHINE_ARN,
            name=execution_name,
            input=json.dumps(execution_input)
        )
        
        print(f"Started Step Functions execution: {response['executionArn']}")
        
        return {
            'statusCode': 200,
            'body': json.dumps({
                'message': f'Started {mode} evaluation',
                'executionArn': response['executionArn']
            })
        }
    except Exception as e:
        print(f"Error starting Step Functions: {str(e)}")
        raise
