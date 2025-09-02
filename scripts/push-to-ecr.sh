#!/bin/bash

# Push Docker image to ECR

set -e

SERVICE_NAME=${1:-"message-processor"}
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
AWS_REGION=${AWS_REGION:-"us-east-1"}
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

echo "Pushing image for service: $SERVICE_NAME"
echo "ECR Registry: $ECR_REGISTRY"

# Login to ECR
echo "Logging into ECR..."
aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $ECR_REGISTRY

# Wait for ECR repository to be created by Crossplane
echo "Waiting for ECR repository to be created..."
for i in {1..30}; do
    if aws ecr describe-repositories --repository-names "$SERVICE_NAME" --region $AWS_REGION 2>/dev/null; then
        echo "-> ECR repository exists"
        break
    fi
    echo "Waiting for repository... ($i/30)"
    sleep 10
done

# Tag and push image
echo "Tagging image..."
docker tag message-processor:latest ${ECR_REGISTRY}/${SERVICE_NAME}:latest

echo "Pushing image..."
docker push ${ECR_REGISTRY}/${SERVICE_NAME}:latest

echo "-> Image pushed successfully"
echo "Image URI: ${ECR_REGISTRY}/${SERVICE_NAME}:latest"
