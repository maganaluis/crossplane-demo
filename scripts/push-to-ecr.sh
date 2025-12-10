#!/bin/bash

# Push Docker image to ECR

set -e

SERVICE_NAME=${1:-"order-processor"}
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
AWS_REGION=${AWS_REGION:-"us-east-2"}
ECR_REPO_NAME="${SERVICE_NAME}-repo"
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
ECR_URI="${ECR_REGISTRY}/${ECR_REPO_NAME}"

echo "🚀 Pushing image for service: $SERVICE_NAME"
echo "📦 ECR Repository: $ECR_REPO_NAME"
echo "🌍 ECR Registry: $ECR_REGISTRY"

# Login to ECR
echo ""
echo "🔐 Logging into ECR..."
aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $ECR_REGISTRY

# Check if ECR repository exists
echo ""
echo "🔍 Checking ECR repository..."
if aws ecr describe-repositories --repository-names "$ECR_REPO_NAME" --region $AWS_REGION 2>/dev/null; then
    echo "✅ ECR repository exists"
else
    echo "❌ ECR repository $ECR_REPO_NAME not found"
    echo "   Please ensure infrastructure is deployed:"
    echo "   kubectl apply -f examples/${SERVICE_NAME}-infra.yaml"
    exit 1
fi

# Build image
echo ""
echo "🔨 Building Docker image..."
cd service-template
docker build -t message-processor:latest .
cd ..

# Tag and push image
echo ""
echo "🏷️  Tagging image..."
docker tag message-processor:latest ${ECR_URI}:latest

echo ""
echo "⬆️  Pushing image..."
docker push ${ECR_URI}:latest

echo ""
echo "✅ Image pushed successfully!"
echo "📍 Image URI: ${ECR_URI}:latest"
