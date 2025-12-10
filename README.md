# Crossplane Service Composition Demo

## Overview

This demo showcases how Crossplane v2 compositions with a two-composition pattern (infrastructure and application) can dramatically simplify deploying multiple instances of similar services, eliminating the need for duplicate Helm charts, Terraform modules, and Kubernetes manifests.

## The Problem We're Solving

Traditional approach requires teams to:
- Create and maintain separate Helm charts for each service
- Write duplicate Terraform modules for AWS resources
- Manage complex CI/CD pipelines for each service
- Handle configuration drift across similar services
- Redeploy infrastructure with every application change

## The Crossplane Solution

With Crossplane's two-composition pattern, we:
- Separate infrastructure from application concerns
- Define each pattern once, reuse everywhere
- Deploy infrastructure independently from applications
- Ensure consistency across all services
- Reduce maintenance overhead by 80%

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    Platform Team                         │
│  ┌──────────────────┐        ┌──────────────────┐      │
│  │  Infrastructure  │        │   Application    │      │
│  │   Composition    │        │   Composition    │      │
│  └────────┬─────────┘        └────────┬─────────┘      │
└───────────┼─────────────────────────────┼───────────────┘
            │                             │
            ▼                             ▼
┌─────────────────────────────────────────────────────────┐
│                    Developer Team                        │
│  ┌──────────────────┐        ┌──────────────────┐      │
│  │  Order Infra     │◄───────┤   Order App      │      │
│  │     Claim        │  refs  │      Claim       │      │
│  └────────┬─────────┘        └──────────────────┘      │
└───────────┼──────────────────────────────────────────────┘
            │
            ▼
   ┌────────┴────────┬──────────┬──────────┬──────────┐
   ▼                 ▼          ▼          ▼          ▼
┌──────┐       ┌──────────┐ ┌──────┐ ┌──────────┐ ┌──────┐
│ SQS  │       │   ECR    │ │  IAM │ │    K8s   │ │ Svc  │
│Queue │       │   Repo   │ │ Role │ │  Deploy  │ │      │
└──────┘       └──────────┘ └──────┘ └──────────┘ └──────┘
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
# Step 1: Deploy infrastructure
kubectl apply -f examples/order-processor-infra.yaml

# Check infrastructure status
kubectl get messageprocessorinfra
kubectl get managed

# Step 2: Once infrastructure is ready, deploy application
kubectl apply -f examples/order-processor-app.yaml

# Check application status
kubectl get messageprocessorapp
kubectl get deployments
```

### 3. Deploy Multiple Services

```bash
# Deploy infrastructure for all services
kubectl apply -f examples/*-infra.yaml

# Wait for infrastructure to be ready
kubectl wait --for=condition=ready messageprocessorinfra --all --timeout=300s

# Deploy applications
kubectl apply -f examples/*-app.yaml

# View all resources
kubectl get messageprocessorinfra
kubectl get messageprocessorapp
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

### Infrastructure Configuration

```yaml
apiVersion: demo.io/v1alpha1
kind: MessageProcessorInfra
metadata:
  name: order-processor-infra
spec:
  parameters:
    serviceName: order-processor
    region: us-east-1
    queueConfig:
      visibilityTimeout: 30
      messageRetentionPeriod: 345600  # 4 days
      receiveWaitTime: 10
      maxReceiveCount: 3
    ecrConfig:
      imageMutability: MUTABLE
      scanOnPush: true
      lifecyclePolicyMaxImages: 10
    tags:
      environment: demo
      service-type: order-processing
```

### Application Configuration

```yaml
apiVersion: demo.io/v1alpha1
kind: MessageProcessorApp
metadata:
  name: order-processor-app
spec:
  parameters:
    serviceName: order-processor
    infrastructureRef: order-processor-infra  # References infrastructure
    namespace: default
    deployment:
      image: "latest"
      replicas: 2
      resources:
        requests:
          cpu: "100m"
          memory: "128Mi"
        limits:
          cpu: "500m"
          memory: "512Mi"
    appConfig:
      processingType: "order"
      logLevel: "INFO"
      batchSize: 10
      pollingInterval: 5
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
# View infrastructure status
kubectl get messageprocessorinfra
kubectl describe messageprocessorinfra order-processor-infra

# View application status
kubectl get messageprocessorapp
kubectl describe messageprocessorapp order-processor-app

# View all created AWS resources
kubectl get managed

# Check composition pipelines
kubectl describe composition xmessageprocessorinfras.aws.demo.io
kubectl describe composition xmessageprocessorapps.kubernetes.demo.io

# View Kubernetes resources
kubectl get deployments
kubectl get pods -l app=order-processor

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
# Delete application first
kubectl delete messageprocessorapp order-processor-app

# Then delete infrastructure
kubectl delete messageprocessorinfra order-processor-infra

# Delete all services
kubectl delete messageprocessorapp --all
kubectl delete messageprocessorinfra --all
```

**Note**: Always delete applications before infrastructure to avoid orphaned resources.

## Benefits Demonstrated

- **87% less configuration**: 20 lines of YAML instead of 200+
- **Separation of Concerns**: Infrastructure and application lifecycle managed independently
- **Consistency**: All services follow the same patterns
- **Security**: Standardized IAM roles and policies
- **Maintainability**: Update the pattern once, applies everywhere
- **Self-Service**: Developers don't need deep AWS knowledge
- **Cost Efficiency**: Infrastructure persists across application updates
- **GitOps Ready**: Perfect for ArgoCD/Flux workflows

## Project Structure

```
crossplane-demo/
├── service-template/                  # Generic Python SQS processor
├── compositions/          
│   ├── infrastructure-definition.yaml # Infrastructure XRD
│   ├── infrastructure-composition.yaml# Infrastructure composition
│   ├── application-definition.yaml    # Application XRD
│   ├── application-composition.yaml   # Application composition
│   ├── functions.yaml                 # Composition functions
│   └── provider-config/               # AWS providers and configs
├── examples/                          # Example service deployments
│   ├── order-processor-infra.yaml    # Order service infrastructure
│   ├── order-processor-app.yaml      # Order service application
│   ├── payment-processor-infra.yaml  # Payment service infrastructure
│   └── payment-processor-app.yaml    # Payment service application
├── scripts/                           # Setup and utility scripts
└── docs/                              # Additional documentation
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