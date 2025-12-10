#!/usr/bin/env python3
"""
Health check script for the message processor
Returns exit code 0 if healthy, 1 if unhealthy
"""

import sys
import os
import boto3
from botocore.exceptions import ClientError

def check_health():
    """Check if the service is healthy"""
    try:
        # Check required environment variables
        queue_url = os.getenv('QUEUE_URL')
        if not queue_url:
            print("ERROR: QUEUE_URL not set")
            return False
        
        # Check if we can connect to AWS
        region = os.getenv('AWS_REGION', 'us-east-1')
        sqs = boto3.client('sqs', region_name=region)
        
        # Try to get queue attributes (lightweight operation)
        sqs.get_queue_attributes(
            QueueUrl=queue_url,
            AttributeNames=['ApproximateNumberOfMessages']
        )
        
        print("HEALTHY: Connected to SQS")
        return True
        
    except ClientError as e:
        print(f"UNHEALTHY: AWS error - {e}")
        return False
    except Exception as e:
        print(f"UNHEALTHY: {e}")
        return False

if __name__ == "__main__":
    if check_health():
        sys.exit(0)
    else:
        sys.exit(1)