#!/bin/bash

# Create ECR registry credentials secret for Kubernetes

set -e

REGION="${1:-us-east-2}"
NAMESPACE="${2:-default}"
SECRET_NAME="${3:-regcred}"

echo "🔐 Creating ECR Registry Secret"
echo "================================"
echo "Region: $REGION"
echo "Namespace: $NAMESPACE"
echo "Secret Name: $SECRET_NAME"
echo ""

# Get ECR login token
echo "📥 Getting ECR authentication token..."
ECR_TOKEN=$(aws ecr get-login-password --region $REGION)

if [ -z "$ECR_TOKEN" ]; then
    echo "❌ Failed to get ECR token. Check AWS credentials and region."
    exit 1
fi

# Get AWS account ID
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com"

echo "✅ Got token for registry: $ECR_REGISTRY"

# Create/update the secret
echo ""
echo "🔧 Creating Kubernetes secret..."
kubectl create secret docker-registry $SECRET_NAME \
    --docker-server=$ECR_REGISTRY \
    --docker-username=AWS \
    --docker-password=$ECR_TOKEN \
    --namespace=$NAMESPACE \
    --dry-run=client -o yaml | kubectl apply -f -

echo ""
echo "✅ Secret '$SECRET_NAME' created/updated in namespace '$NAMESPACE'"
echo ""
echo "📝 Note: ECR tokens expire after 12 hours. You may need to refresh this secret periodically."
echo ""
echo "To use this secret in your deployments, add to your pod spec:"
echo "  imagePullSecrets:"
echo "  - name: $SECRET_NAME"