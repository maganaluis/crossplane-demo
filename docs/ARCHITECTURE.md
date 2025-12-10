# Architecture Documentation

## System Architecture

The Crossplane demo implements a two-composition pattern that separates infrastructure concerns from application deployment, providing a clean abstraction layer for cloud-native services.

## Design Principles

### 1. Separation of Concerns
- **Infrastructure Layer**: Stable, long-lived AWS resources
- **Application Layer**: Dynamic, frequently updated Kubernetes workloads
- **Clear Boundaries**: Each layer has distinct ownership and lifecycle

### 2. Composition Reusability
- **Generic Patterns**: One composition serves multiple service types
- **Parameterization**: Behavior customization through simple configuration
- **DRY Principle**: Eliminate duplication across services

### 3. GitOps Compatibility
- **Declarative Configuration**: Everything defined in YAML
- **Version Control**: All changes tracked in Git
- **Automated Reconciliation**: Crossplane ensures desired state

## Component Architecture

### Infrastructure Composition

```yaml
XMessageProcessorInfra
├── AWS Resources
│   ├── SQS Queue (Main)
│   ├── SQS Queue (DLQ)
│   ├── ECR Repository
│   ├── ECR Lifecycle Policy
│   ├── IAM Role
│   └── IAM Policy
└── Outputs
    ├── Queue URLs/ARNs
    ├── Repository URI/ARN
    └── IAM Role/Policy ARNs
```

**Key Features**:
- Region-specific deployment
- Configurable retention and visibility
- Automatic tagging for cost allocation
- IRSA support for EKS

### Application Composition

```yaml
XMessageProcessorApp
├── Kubernetes Resources
│   ├── ServiceAccount (with IRSA)
│   ├── ConfigMap (app config)
│   ├── Secret (sensitive data)
│   ├── Deployment (workload)
│   └── Service (networking)
└── References
    └── Infrastructure Outputs
```

**Key Features**:
- Namespace isolation
- Resource limits and requests
- Health checks and probes
- Environment-specific configuration

## Data Flow

```
┌──────────────┐
│   Client     │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│   Service    │
│  (ClusterIP) │
└──────┬───────┘
       │
       ▼
┌──────────────┐     ┌──────────────┐
│  Deployment  │────►│     ECR      │
│   (Pods)     │     │  Repository  │
└──────┬───────┘     └──────────────┘
       │
       ▼
┌──────────────┐     ┌──────────────┐
│  SQS Queue   │────►│     DLQ      │
│   (Main)     │     │  (Failures)  │
└──────────────┘     └──────────────┘
```

## Composition Pipeline

### Infrastructure Pipeline

1. **Patch and Transform Function**
   - Creates AWS resources
   - Applies patches from claim
   - Transforms values (formatting, type conversion)

2. **Auto Ready Function**
   - Monitors resource status
   - Sets composition readiness
   - Enables dependent deployments

### Application Pipeline

1. **Go Templating Function**
   - Reads infrastructure outputs
   - Generates dynamic configurations
   - Creates reference objects

2. **Patch and Transform Function**
   - Creates Kubernetes resources
   - Injects infrastructure references
   - Applies application configuration

3. **Auto Ready Function**
   - Validates deployment status
   - Checks pod readiness
   - Reports overall health

## Security Architecture

### Network Security
- **Private Subnets**: Resources deployed in private network segments
- **Security Groups**: Restrictive ingress/egress rules
- **Service Mesh Ready**: Prepared for Istio/Linkerd integration

### Identity and Access
- **IRSA**: Pod-level AWS permissions
- **Least Privilege**: Minimal required permissions
- **Role Separation**: Infrastructure vs application roles

### Data Protection
- **Encryption at Rest**: SQS and ECR encryption enabled
- **Encryption in Transit**: TLS for all communications
- **Secret Management**: Kubernetes secrets for sensitive data

## Scalability Patterns

### Horizontal Scaling
- **Deployment Replicas**: Configurable pod count
- **HPA Support**: Ready for autoscaling policies
- **Queue-based Scaling**: Scale based on SQS depth

### Resource Optimization
- **Request/Limit Tuning**: Right-sized containers
- **ECR Lifecycle**: Automatic image cleanup
- **DLQ Management**: Failed message handling

## Observability

### Metrics
- **CloudWatch**: AWS resource metrics
- **Prometheus Ready**: Kubernetes metrics export
- **Custom Metrics**: Application-specific measurements

### Logging
- **Structured Logging**: JSON format for parsing
- **Log Levels**: Configurable verbosity
- **Centralized Collection**: Ready for ELK/CloudWatch

### Tracing
- **OpenTelemetry Ready**: Instrumentation hooks
- **Correlation IDs**: Request tracking
- **Distributed Tracing**: Cross-service visibility

## Deployment Strategies

### Blue-Green Deployment
```yaml
# Deploy new infrastructure
kubectl apply -f order-processor-infra-v2.yaml

# Switch application to new infrastructure
kubectl patch messageprocessorapp order-processor-app \
  --type merge -p '{"spec":{"parameters":{"infrastructureRef":"order-processor-infra-v2"}}}'
```

### Canary Deployment
```yaml
# Deploy canary application with lower replicas
kubectl apply -f order-processor-app-canary.yaml

# Monitor and gradually increase traffic
kubectl scale deployment order-processor-canary --replicas=3
```

### Rolling Update
```yaml
# Update application image
kubectl patch messageprocessorapp order-processor-app \
  --type merge -p '{"spec":{"parameters":{"deployment":{"image":"v2.0.0"}}}}'
```

## Disaster Recovery

### Backup Strategy
- **Infrastructure State**: Crossplane stores in etcd
- **Application State**: Persistent volumes backup
- **Queue Messages**: DLQ for failed processing

### Recovery Procedures
1. **Infrastructure Recovery**
   ```bash
   kubectl apply -f backups/infrastructure/
   ```

2. **Application Recovery**
   ```bash
   kubectl apply -f backups/applications/
   ```

3. **Data Recovery**
   - Restore from S3 backups
   - Reprocess DLQ messages
   - Validate data integrity

## Multi-Environment Support

### Environment Separation
```
environments/
├── dev/
│   ├── infrastructure/
│   └── applications/
├── staging/
│   ├── infrastructure/
│   └── applications/
└── prod/
    ├── infrastructure/
    └── applications/
```

### Configuration Management
- **Kustomize Overlays**: Environment-specific patches
- **Sealed Secrets**: Encrypted secrets in Git
- **External Secrets**: Integration with AWS Secrets Manager

## Performance Considerations

### Resource Optimization
- **CPU/Memory Limits**: Prevent resource exhaustion
- **Connection Pooling**: Efficient AWS API usage
- **Batch Processing**: SQS batch operations

### Latency Reduction
- **Regional Deployment**: Resources in same region
- **Caching Strategies**: ConfigMap caching
- **Efficient Polling**: Long-polling for SQS

## Integration Points

### CI/CD Pipeline
```yaml
stages:
  - validate:
      - crossplane validate
      - policy checks
  - deploy-infra:
      - kubectl apply -f infrastructure/
      - wait for ready
  - build:
      - docker build
      - docker push to ECR
  - deploy-app:
      - kubectl apply -f applications/
      - smoke tests
```

### External Systems
- **Service Mesh**: Istio/Linkerd integration ready
- **API Gateway**: Ingress controller compatible
- **Monitoring**: Prometheus/Grafana compatible
- **Secret Management**: External secrets operator ready

## Future Architecture Enhancements

### Short-term
- Add service mesh configurations
- Implement pod disruption budgets
- Create network policies

### Medium-term
- Multi-region deployment patterns
- Database provisioning compositions
- Event-driven architectures with EventBridge

### Long-term
- GitOps operator integration
- Policy-as-code with OPA
- Cost optimization compositions