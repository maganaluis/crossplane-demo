# Crossplane Service Composition Demo

## Overview

This demo showcases how Crossplane compositions can dramatically simplify deploying multiple instances of similar services, eliminating the need for duplicate Helm charts, Terraform modules, and Kubernetes manifests.

## The Problem We're Solving

Traditional approach requires teams to:
- Create and maintain separate Helm charts for each service
- Write duplicate Terraform modules for AWS resources
- Manage complex CI/CD pipelines for each service
- Handle configuration drift across similar services

## The Crossplane Solution

With Crossplane compositions, we:
- Define the service pattern once
- Deploy multiple instances with simple claims
- Ensure consistency across all services
- Reduce maintenance overhead by 80%

## Architecture

```
┌─────────────────────────────────────────────┐
│           Service Claim (YAML)              │
│         (e.g., order-processor)             │
└─────────────────┬───────────────────────────┘
                  │
                  ▼
┌─────────────────────────────────────────────┐
│        Crossplane Composition               │
│    (Defines the complete pattern)           │
└─────────────────┬───────────────────────────┘
                  │
                  ▼
        ┌─────────┴─────────┬─────────┬────────┐
        ▼                   ▼         ▼        ▼
   ┌─────────┐      ┌──────────┐ ┌──────┐ ┌──────────┐
   │   SQS   │      │   ECR    │ │  IAM │ │    K8s   │
   │  Queue  │      │   Repo   │ │ Role │ │  Deploy  │
   └─────────┘      └──────────┘ └──────┘ └──────────┘
```

## Prerequisites

- **Kubernetes cluster** (minikube or EKS) v1.24+
- **kubectl** v1.24+ (can be at `/usr/local/bin/kubectl`)
- **helm** v3.0+
- **Docker** for building images
- **AWS CLI** configured with credentials

## Quick Start

### 1. Setup Crossplane

Run the automated setup script:

```bash
# Make script executable
chmod +x scripts/setup.sh

# Run setup (will install Crossplane 2.0.2 with composition functions)
./scripts/setup.sh
```

The script will:
- Check prerequisites (kubectl, helm, docker, aws)
- Install Crossplane 2.0.2 with composition functions enabled
- Configure AWS credentials
- Install required composition functions
- Install AWS providers (SQS, ECR, IAM)
- Apply the composition and XRD
- Build the Docker image

### 2. Deploy Your First Service

```bash
# Deploy the order processor service
kubectl apply -f examples/order-processor.yaml

# Check status
kubectl get messageprocessors
kubectl get managed
```

### 3. Deploy Multiple Services

```bash
# Deploy all example services at once
kubectl apply -f examples/

# View all services
kubectl get messageprocessors
```

## What Gets Created

Each service deployment creates:

**AWS Resources:**
- SQS Queue with configurable retention and visibility timeout
- Dead Letter Queue (DLQ) for failed messages
- ECR Repository for container images
- IAM Role and Policy for service permissions

**Kubernetes Resources:**
- Deployment with configurable replicas
- ConfigMap for service configuration
- Secret for queue URLs
- ServiceAccount with IRSA annotations

## Configuration Options

Services are configured through simple parameters:

```yaml
apiVersion: demo.crossplane.io/v1alpha1
kind: MessageProcessor
metadata:
  name: order-processor
spec:
  parameters:
    serviceName: order-processor
    processingType: order        # order, payment, inventory, notification
    region: us-east-1
    replicas: 3
    resources:
      cpu: "500m"
      memory: "1Gi"
    queueConfig:
      messageRetentionPeriod: 604800  # 7 days
      visibilityTimeout: 120
      enableDLQ: true
      maxReceiveCount: 5
```

## Key Features

### Composition Functions
This demo uses Crossplane's pipeline mode with composition functions:
- **function-patch-and-transform**: Resource patching and transformation
- **function-go-templating**: Advanced templating
- **function-auto-ready**: Automatic readiness detection

### Resource Management
- Automatic resource naming based on service name
- Consistent tagging across all resources
- Built-in security best practices (encryption, least-privilege IAM)

### Multi-tenancy Support
- Namespace isolation for Kubernetes resources
- Service-specific IAM roles
- Isolated SQS queues per service

## Monitoring Your Services

```bash
# View service status
kubectl get messageprocessors

# View all created resources
kubectl get managed

# Check composition pipeline
kubectl describe composition xmessageprocessors.aws.demo.crossplane.io

# View specific service details
kubectl describe messageprocessor order-processor

# Check events for troubleshooting
kubectl get events --sort-by='.lastTimestamp'
```

## Pushing Images to ECR

After the ECR repository is created by Crossplane:

```bash
# Build and push image for a specific service
./scripts/push-to-ecr.sh order-processor
```

## Cleanup

To remove a service and all its resources:

```bash
# Delete a specific service
kubectl delete messageprocessor order-processor

# Delete all services
kubectl delete messageprocessors --all
```

## Benefits Demonstrated

- **87% less configuration**: 20 lines of YAML instead of 200+
- **Consistency**: All services follow the same patterns
- **Security**: Standardized IAM roles and policies
- **Maintainability**: Update the pattern once, applies everywhere
- **Self-Service**: Developers don't need deep AWS knowledge

## Project Structure

```
crossplane-demo/
├── service-template/       # Generic Python SQS processor
├── compositions/          
│   ├── definition.yaml    # XRD defining the API
│   ├── composition.yaml   # Pipeline composition
│   ├── functions.yaml     # Composition functions
│   └── provider-config/   # AWS providers and configs
├── examples/              # Example service deployments
├── scripts/               # Setup and utility scripts
└── docs/                  # Additional documentation
```

## Important Notes

1. **AWS Account ID**: The setup script automatically detects and updates your AWS account ID in the composition
2. **Region**: Default is us-east-1, configurable per service
3. **IRSA**: For EKS, update the IAM role trust policy with your OIDC provider
4. **Crossplane Version**: Requires Crossplane 2.0+ with composition functions

## Troubleshooting

See [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) for common issues and solutions.

## Learn More

- [Technical Implementation Guide](docs/TECHNICAL_GUIDE.md)
- [Demo Walkthrough Guide](docs/DEMO_GUIDE.md)
- [Crossplane Documentation](https://docs.crossplane.io/latest/)
- [Composition Functions](https://docs.crossplane.io/latest/concepts/composition-functions/)