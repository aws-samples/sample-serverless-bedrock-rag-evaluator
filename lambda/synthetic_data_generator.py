import json
import boto3
import os
from datetime import datetime
import tempfile
from langchain.text_splitter import RecursiveCharacterTextSplitter
from langchain_community.document_loaders import PyPDFLoader

def lambda_handler(event, context):
    """Generate synthetic Q&A dataset from PDF documents"""
    
    # Initialize boto3 clients inside handler
    global s3_client, bedrock_runtime
    s3_client = boto3.client('s3')
    bedrock_runtime = boto3.client('bedrock-runtime')
    
    print(f"Lambda invoked with event: {json.dumps(event)}")
    
    action = event.get('action', 'generate')
    print(f"Action: {action}")
    
    if action == 'generate':
        return generate_synthetic_data(event)
    else:
        return {
            'statusCode': 400,
            'body': {'error': f'Unknown action: {action}'}
        }

def generate_synthetic_data(event):
    """Generate Q&A pairs from PDF chunks"""
    
    print("Starting synthetic data generation...")
    
    source_bucket = event['source_bucket']
    source_prefix = event.get('source_prefix', 'pdfs/')
    output_bucket = event['output_bucket']
    output_prefix = event.get('output_prefix', 'datasets/')
    model_id = event.get('model_id', 'meta.llama3-70b-instruct-v1:0')
    max_chunks = event.get('max_chunks', 20)
    
    print(f"Config: source_bucket={source_bucket}, source_prefix={source_prefix}")
    print(f"Config: output_bucket={output_bucket}, output_prefix={output_prefix}")
    print(f"Config: model_id={model_id}, max_chunks={max_chunks}")
    schema_type = event.get('schema_type', 'prompt_with_gt')
    
    try:
        # List PDF files
        print(f"Listing PDFs in s3://{source_bucket}/{source_prefix}")
        response = s3_client.list_objects_v2(
            Bucket=source_bucket,
            Prefix=source_prefix
        )
        
        if 'Contents' not in response:
            print("No contents found in S3 response")
            return {
                'statusCode': 404,
                'body': {'error': 'No PDF files found'}
            }
        
        pdf_files = [obj['Key'] for obj in response['Contents'] if obj['Key'].endswith('.pdf')]
        print(f"Found {len(pdf_files)} PDF files: {pdf_files}")
        
        if not pdf_files:
            print("No PDF files with .pdf extension found")
            return {
                'statusCode': 404,
                'body': {'error': 'No PDF files found'}
            }
        
        # Process first PDF (can be extended to process multiple files if needed)
        pdf_key = pdf_files[0]
        print(f"Processing PDF: {pdf_key}")
        
        chunks = extract_text_chunks(source_bucket, pdf_key)
        print(f"Extracted {len(chunks)} text chunks from PDF")
        
        # Limit chunks
        chunks = chunks[:max_chunks]
        print(f"Processing {len(chunks)} chunks (limited by max_chunks={max_chunks})")
        
        # Generate Q&A pairs
        qa_pairs = []
        for i, chunk in enumerate(chunks):
            print(f"Generating Q&A for chunk {i+1}/{len(chunks)}")
            qa_pair = generate_qa_pair(chunk, model_id)
            if qa_pair:
                qa_pairs.append(qa_pair)
                print(f"  ✓ Generated Q&A pair {len(qa_pairs)}")
            else:
                print(f"  ✗ Failed to generate Q&A pair")
        
        print(f"Total Q&A pairs generated: {len(qa_pairs)}")
        
        # Convert to evaluation format
        print(f"Converting to evaluation format (schema_type={schema_type})")
        dataset = convert_to_evaluation_format(qa_pairs, schema_type)
        print(f"Dataset has {len(dataset)} entries")
        
        # Save to S3
        timestamp = datetime.now().strftime('%Y%m%d-%H%M%S')
        output_key = f"{output_prefix}synthetic_dataset_{timestamp}.jsonl"
        
        print(f"Saving dataset to s3://{output_bucket}/{output_key}")
        save_to_s3(output_bucket, output_key, dataset)
        print("Dataset saved successfully")
        
        return {
            'statusCode': 200,
            'body': {
                'dataset_uri': f"s3://{output_bucket}/{output_key}",
                'num_qa_pairs': len(qa_pairs),
                'message': 'Synthetic dataset generated successfully'
            }
        }
        
    except Exception as e:
        print(f"ERROR: {type(e).__name__}: {str(e)}")
        import traceback
        print(f"Traceback: {traceback.format_exc()}")
        return {
            'statusCode': 500,
            'body': {'error': str(e)}
        }

def extract_text_chunks(bucket, key):
    """Extract text chunks from PDF using PyPDF and LangChain"""
    try:
        print(f"Downloading PDF from s3://{bucket}/{key}")
        
        # Create temp file for PDF
        tmp_file = tempfile.NamedTemporaryFile(delete=False, suffix='.pdf')
        try:
            s3_client.download_fileobj(bucket, key, tmp_file)
            tmp_file.flush()
            tmp_file.close()
            tmp_path = tmp_file.name
        except Exception:
            tmp_file.close()
            raise
        print(f"PDF downloaded to {tmp_path}")
        
        # Load PDF using LangChain PyPDFLoader
        print("Loading PDF with PyPDFLoader")
        loader = PyPDFLoader(tmp_path)
        documents = loader.load()
        print(f"Loaded {len(documents)} pages from PDF")
        
        # Split into chunks using RecursiveCharacterTextSplitter
        print("Splitting documents into chunks")
        text_splitter = RecursiveCharacterTextSplitter(
            chunk_size=2500,
            chunk_overlap=100,
            separators=["\n\n", "\n", ".", " ", ""]
        )
        
        chunks = text_splitter.split_documents(documents)
        print(f"Created {len(chunks)} text chunks")
        
        # Clean up temp file
        os.unlink(tmp_path)
        print("Temp file cleaned up")
        
        # Return just the text content as list of strings
        return [chunk.page_content for chunk in chunks]
        
    except Exception as e:
        print(f"Error extracting chunks: {type(e).__name__}: {str(e)}")
        import traceback
        print(f"Traceback: {traceback.format_exc()}")
        return []

def generate_qa_pair(chunk, model_id):
    """Generate question and answer from text chunk"""
    
    question_prompt = f"""<|begin_of_text|><|start_header_id|>user<|end_header_id|>

Here is some context:
{chunk}

Generate 1 question that can be answered using this context. The question should:
- Make sense without the context
- Be fully answerable from the context
- Be moderate difficulty
- Be under 10 words

Output only the question with a "?" at the end.<|eot_id|><|start_header_id|>assistant<|end_header_id|>

"""
    
    try:
        question = invoke_model(question_prompt, model_id)
        
        if not question or len(question.strip()) < 5:
            return None
        
        answer_prompt = f"""<|begin_of_text|><|start_header_id|>user<|end_header_id|>

Context: {chunk}
Question: {question}

Generate a precise, concise answer to the question using only the context provided.
Output only the answer as a sentence.<|eot_id|><|start_header_id|>assistant<|end_header_id|>

"""
        
        answer = invoke_model(answer_prompt, model_id)
        
        if not answer or len(answer.strip()) < 5:
            return None
        
        return {
            'question': question.strip(),
            'answer': answer.strip()
        }
        
    except Exception as e:
        print(f"Error generating Q&A: {type(e).__name__}: {str(e)}")
        import traceback
        print(f"Traceback: {traceback.format_exc()}")
        return None

def invoke_model(prompt, model_id):
    """Invoke Bedrock model"""
    try:
        body = json.dumps({
            "prompt": prompt,
            "temperature": 0.5,
            "max_gen_len": 512
        })
        
        print(f"Invoking Bedrock model: {model_id}")
        response = bedrock_runtime.invoke_model(
            modelId=model_id,
            body=body
        )
        
        response_body = json.loads(response['body'].read())
        print(f"Response body keys: {list(response_body.keys())}")
        print(f"Full response body: {json.dumps(response_body)[:500]}")
        generation = response_body.get('generation', '').strip()
        print(f"Bedrock response received: {len(generation)} chars")
        return generation
    except Exception as e:
        print(f"!!! Bedrock invoke_model FAILED !!!")
        print(f"Error type: {type(e).__name__}")
        print(f"Error message: {str(e)}")
        import traceback
        print(f"Full traceback:\n{traceback.format_exc()}")
        return None

def convert_to_evaluation_format(qa_pairs, schema_type):
    """Convert Q&A pairs to Bedrock evaluation format"""
    
    dataset = []
    
    for qa in qa_pairs:
        if schema_type == 'prompt_only':
            record = {
                "conversationTurns": [{
                    "prompt": {
                        "content": [{"text": qa['question']}]
                    },
                    "referenceResponses": []
                }]
            }
        else:  # prompt_with_gt
            record = {
                "conversationTurns": [{
                    "prompt": {
                        "content": [{"text": qa['question']}]
                    },
                    "referenceResponses": [{
                        "content": [{"text": qa['answer']}]
                    }]
                }]
            }
        
        dataset.append(record)
    
    return dataset

def save_to_s3(bucket, key, dataset):
    """Save dataset to S3 in JSONL format"""
    
    jsonl_content = '\n'.join([json.dumps(record) for record in dataset])
    
    s3_client.put_object(
        Bucket=bucket,
        Key=key,
        Body=jsonl_content.encode('utf-8'),
        ContentType='application/jsonl'
    )
