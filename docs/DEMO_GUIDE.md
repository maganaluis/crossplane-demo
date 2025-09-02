# Crossplane Service Composition Demo Guide

## Overview

This demo showcases how Crossplane can dramatically simplify infrastructure and service deployment through the power of compositions. Instead of maintaining separate Terraform modules, Helm charts, and CI/CD pipelines for each service, we define the pattern once and reuse it everywhere.

## Key Concepts Demonstrated

### 1. **Composition Pattern**
- Define infrastructure and application patterns once
- Reuse across multiple services with different configurations
- Ensure consistency and best practices

### 2. **Self-Service Infrastructure**
- Developers can deploy complete services without deep AWS knowledge
- Simple YAML files instead of complex Terraform/Helm
- GitOps-friendly approach

### 3. **Reduced Complexity**
- 70-80% reduction in configuration code
- Single source of truth for service patterns
- Automatic resource lifecycle management

## The Service Pattern

Our composition creates a complete microservice infrastructure:

```
┌─────────────────────────────┐
│     Service Instance        │
├─────────────────────────────┤
│ • SQS Queue                 │
│ • Dead Letter Queue         │
│ • ECR Repository            │
│ • IAM Role & Policy         │
│ • K8s ServiceAccount        │
│ • K8s ConfigMap & Secret    │
│ • K8s Deployment            │
└─────────────────────────────┘
```

## Running the Demo

### Prerequisites Setup

1. **Start Kubernetes** (for local testing):
```bash
minikube start --memory=4096 --cpus=2
# OR use your existing cluster
```

2. **Configure AWS CLI**:
```bash
aws configure
# Enter your AWS Access Key ID, Secret Access Key, and region
```

3. **Run the setup script**:
```bash
chmod +x scripts/*.sh
./scripts/setup.sh
```

The script will:
- Check for kubectl, helm, docker, aws (handles non-standard paths)
- Install Crossplane 2.0.2 with composition functions
- Configure AWS credentials automatically
- Install verified function versions
- Update your AWS Account ID automatically

### Verify Installation

```bash
# Check Crossplane
kubectl get providers
kubectl get functions

# Should see:
# - provider-aws-sqs, provider-aws-ecr, provider-aws-iam (all Healthy)
# - function-patch-and-transform, function-go-templating, function-auto-ready (all Installed and Healthy)
```

### Manual Demo Steps

#### Step 1: Deploy Order Processor
```bash
kubectl apply -f examples/order-processor.yaml
```

Watch the resources being created:
```bash
# Check claim status
kubectl get messageprocessors

# Watch managed AWS resources appear
kubectl get managed -w

# You should see:
# - queue.sqs.aws.upbound.io/order-processor-queue
# - queue.sqs.aws.upbound.io/order-processor-dlq
# - repository.ecr.aws.upbound.io/order-processor-repo (if ECR provider is ready)
# - role.iam.aws.upbound.io/order-processor-role
# - policy.iam.aws.upbound.io/order-processor-policy
```

#### Step 2: Deploy All Services
```bash
kubectl apply -f examples/
```

#### Step 3: Check Resources
```bash
# Crossplane resources
kubectl get messageprocessors

# AWS resources
kubectl get queue,repository,role,policy

# Kubernetes resources
kubectl get deployment,configmap,secret,serviceaccount | grep order

# Detailed status
kubectl describe messageprocessor order-processor
```

#### Step 4: Send Test Messages
```bash
./scripts/send-test-message.sh order-processor order
./scripts/send-test-message.sh payment-processor payment
```

#### Step 5: View Logs
```bash
# Once the deployment is ready (after pushing image)
kubectl logs -l app=order-processor -f
```

## Demo Scenarios

### Scenario 1: Deploy a Single Service
Shows how to deploy one instance of the service pattern with just 20 lines of YAML.

### Scenario 2: Deploy Multiple Services
Demonstrates deploying multiple services (order-processor, payment-processor, inventory-processor) with minimal configuration.

### Scenario 3: Update All Services
Shows how updating the composition automatically updates all services.

## What You've Accomplished

By deploying just one 20-line YAML file, you've created:

**AWS Infrastructure:**
- ✅ SQS Queue with custom retention and visibility timeout
- ✅ Dead Letter Queue for failed messages
- ✅ ECR Repository for container images
- ✅ IAM Role with least-privilege permissions
- ✅ IAM Policy for SQS and ECR access

**Kubernetes Resources:**
- ✅ Deployment with configurable replicas
- ✅ ConfigMap with service configuration
- ✅ Secret with queue URLs
- ✅ ServiceAccount with IRSA annotations

**Compare this to traditional approach:**
- ❌ 50+ lines of Terraform for AWS resources
- ❌ 100+ lines of Helm charts for Kubernetes
- ❌ Complex CI/CD pipeline configuration
- ❌ Manual coordination between teams

## Benefits Demonstrated

### For Developers
- **Simple**: Just 20 lines of YAML to deploy a complete service
- **Fast**: Service ready in minutes, not hours
- **Consistent**: All services follow the same patterns

### For Platform Teams
- **Maintainable**: Update the pattern once, applies everywhere
- **Governable**: Enforce security and compliance in the composition
- **Observable**: Single control plane for all infrastructure

### For Organizations
- **Cost Effective**: Reduce duplicate effort across teams
- **Scalable**: Easy to onboard new services and teams
- **Reliable**: Consistent patterns reduce errors

## Comparison with Traditional Approaches

### Traditional Approach (Per Service)
```
terraform/
├── modules/
│   ├── sqs/           (50 lines)
│   ├── ecr/           (30 lines)
│   ├── iam/           (70 lines)
│   └── main.tf        (50 lines)
helm/
├── templates/
│   ├── deployment.yaml (80 lines)
│   ├── configmap.yaml  (20 lines)
│   ├── secret.yaml     (15 lines)
│   └── values.yaml     (35 lines)
.github/
└── workflows/
    └── deploy.yaml     (100 lines)

Total: ~450 lines × N services
```

### Crossplane Approach
```
Composition: 440 lines (written once)
Per service: 20 lines

Total: 440 + (20 × N services)
```

For 10 services:
- Traditional: 4,500 lines
- Crossplane: 640 lines
- **Reduction: 86%**

## Advanced Scenarios

### Updating All Services

To add CloudWatch metrics to all services:

1. Edit `compositions/composition.yaml`
2. Add CloudWatch Alarm resource
3. All existing services automatically get alarms

### Environment-Specific Configurations

Create environment-specific compositions:
```yaml
apiVersion: demo.crossplane.io/v1alpha1
kind: MessageProcessor
metadata:
  name: order-processor-prod
spec:
  parameters:
    serviceName: order-processor
    processingType: order
    region: us-east-1
    replicas: 10  # More replicas for production
    resources:
      cpu: "2"
      memory: "4Gi"  # More resources for production
```

### Multi-Region Deployment

Deploy the same service to multiple regions:
```yaml
---
apiVersion: demo.crossplane.io/v1alpha1
kind: MessageProcessor
metadata:
  name: order-processor-us-east-1
spec:
  parameters:
    serviceName: order-processor-use1
    region: us-east-1
---
apiVersion: demo.crossplane.io/v1alpha1
kind: MessageProcessor
metadata:
  name: order-processor-eu-west-1
spec:
  parameters:
    serviceName: order-processor-euw1
    region: eu-west-1
```

## Troubleshooting

See [TROUBLESHOOTING.md](./TROUBLESHOOTING.md) for detailed solutions to common issues.

### Quick Checks
```bash
# If resources aren't creating
kubectl describe xmessageprocessor order-processor-xxxxx | grep Events -A 10

# If deployment isn't ready
kubectl describe deployment order-processor

# Check function logs
kubectl logs -n crossplane-system deployment/crossplane | tail -50
```

## Next Steps

1. **Push Docker Images**: Use `./scripts/push-to-ecr.sh <service-name>` after ECR is created
2. **Customize the Composition**: Add more AWS resources (RDS, ElastiCache, etc.)
3. **Create New Patterns**: Build compositions for web services, APIs, etc.
4. **Implement GitOps**: Use ArgoCD or Flux with Crossplane
5. **Add Monitoring**: Integrate with Prometheus and Grafana

## Conclusion

This demo shows how Crossplane transforms infrastructure management from a complex, error-prone process to a simple, consistent, and scalable approach. By defining patterns once and reusing them everywhere, teams can focus on delivering value rather than managing infrastructure complexity.