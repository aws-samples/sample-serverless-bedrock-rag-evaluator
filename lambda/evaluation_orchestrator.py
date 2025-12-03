import json
import boto3
import time
from datetime import datetime

bedrock_client = boto3.client('bedrock')

def lambda_handler(event, context):
    """
    Orchestrates RAG evaluation jobs using Amazon Bedrock
    """
    
    action = event.get('action', 'create_evaluation')
    
    if action == 'create_evaluation':
        return create_evaluation_job(event)
    elif action == 'check_status':
        return check_evaluation_status(event)
    elif action == 'get_results':
        return get_evaluation_results(event)
    else:
        return {
            'statusCode': 400,
            'body': json.dumps({'error': f'Unknown action: {action}'})
        }

def create_evaluation_job(event):
    """Create a new evaluation job"""
    
    job_name = f"rag-eval-{datetime.now().strftime('%Y-%m-%d-%H-%M-%S')}"
    
    # Extract parameters from event
    knowledge_base_id = event['knowledge_base_id']
    input_data_uri = event['input_data_uri']
    output_path = event['output_path']
    
    # Get the Knowledge Base's service role instead of using our role
    role_arn = "${role_arn}"
    
    evaluation_type = event.get('evaluation_type', 'retrieve_and_generate')
    
    try:
        if evaluation_type == 'retrieval_only':
            response = create_retrieval_evaluation(
                job_name, knowledge_base_id, input_data_uri, output_path, role_arn, event
            )
        else:
            response = create_retrieve_generate_evaluation(
                job_name, knowledge_base_id, input_data_uri, output_path, role_arn, event
            )
        
        return {
            'statusCode': 200,
            'body': {
                'job_arn': response['jobArn'],
                'job_name': job_name,
                'status': 'CREATED'
            }
        }
    except Exception as e:
        return {
            'statusCode': 500,
            'body': {'error': str(e)}
        }

def create_retrieval_evaluation(job_name, knowledge_base_id, input_data_uri, output_path, role_arn, event):
    """Create retrieval-only evaluation job"""
    
    return bedrock_client.create_evaluation_job(
        jobName=job_name,
        jobDescription="RAG Retrieval Evaluation",
        roleArn=role_arn,
        applicationType="RagEvaluation",
        inferenceConfig={
            "ragConfigs": [{
                "knowledgeBaseConfig": {
                    "retrieveConfig": {
                        "knowledgeBaseId": knowledge_base_id,
                        "knowledgeBaseRetrievalConfiguration": {
                            "vectorSearchConfiguration": {
                                "numberOfResults": event.get('num_results', 5),
                                "overrideSearchType": event.get('search_type', 'HYBRID')
                            }
                        }
                    }
                }
            }]
        },
        outputDataConfig={
            "s3Uri": output_path
        },
        evaluationConfig={
            "automated": {
                "datasetMetricConfigs": [{
                    "taskType": "Retrieval",
                    "dataset": {
                        "name": "RagDataset",
                        "datasetLocation": {
                            "s3Uri": input_data_uri
                        }
                    },
                    "metricNames": [
                        "Builtin.ContextRelevance",
                        "Builtin.ContextCoverage"
                    ]
                }],
                "evaluatorModelConfig": {
                    "bedrockEvaluatorModels": [{
                        "modelIdentifier": event.get('evaluator_model', 'mistral.mistral-large-2402-v1:0')
                    }]
                }
            }
        }
    )

def create_retrieve_generate_evaluation(job_name, knowledge_base_id, input_data_uri, output_path, role_arn, event):
    """Create retrieve and generate evaluation job"""
    
    return bedrock_client.create_evaluation_job(
        jobName=job_name,
        jobDescription="RAG Retrieve and Generate Evaluation",
        roleArn=role_arn,
        applicationType="RagEvaluation",
        inferenceConfig={
            "ragConfigs": [{
                "knowledgeBaseConfig": {
                    "retrieveAndGenerateConfig": {
                        "type": "KNOWLEDGE_BASE",
                        "knowledgeBaseConfiguration": {
                            "knowledgeBaseId": knowledge_base_id,
                            "modelArn": event.get('generator_model', 'anthropic.claude-3-sonnet-20240229-v1:0'),
                            "retrievalConfiguration": {
                                "vectorSearchConfiguration": {
                                    "numberOfResults": event.get('num_results', 5),
                                    "overrideSearchType": event.get('search_type', 'HYBRID')
                                }
                            }
                        }
                    }
                }
            }]
        },
        outputDataConfig={
            "s3Uri": output_path
        },
        evaluationConfig={
            "automated": {
                "datasetMetricConfigs": [{
                    "taskType": "QuestionAndAnswer",
                    "dataset": {
                        "name": "RagDataset",
                        "datasetLocation": {
                            "s3Uri": input_data_uri
                        }
                    },
                    "metricNames": event.get('metrics', [
                        "Builtin.Correctness",
                        "Builtin.Completeness",
                        "Builtin.Helpfulness",
                        "Builtin.Faithfulness"
                    ])
                }],
                "evaluatorModelConfig": {
                    "bedrockEvaluatorModels": [{
                        "modelIdentifier": event.get('evaluator_model', 'mistral.mistral-large-2402-v1:0')
                    }]
                }
            }
        }
    )

def check_evaluation_status(event):
    """Check the status of an evaluation job"""
    
    job_arn = event['job_arn']
    
    try:
        response = bedrock_client.get_evaluation_job(jobIdentifier=job_arn)
        
        return {
            'statusCode': 200,
            'body': {
                'status': response['status'],
                'job_arn': job_arn,
                'creation_time': response.get('creationTime', '').isoformat() if response.get('creationTime') else None,
                'end_time': response.get('endTime', '').isoformat() if response.get('endTime') else None
            }
        }
    except Exception as e:
        return {
            'statusCode': 500,
            'body': {'error': str(e)}
        }

def get_evaluation_results(event):
    """Get evaluation results from S3"""
    
    output_path = event['output_path']
    
    # This would typically parse S3 results
    # For now, return the output path
    return {
        'statusCode': 200,
        'body': {
            'results_location': output_path,
            'message': 'Results available at S3 location'
        }
    }
