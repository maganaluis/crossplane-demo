# Crossplane Technical Implementation Guide

## Overview

This demo uses Crossplane 2.0.2 with composition functions, representing the latest approach to cloud-native infrastructure management. The architecture enables powerful, reusable infrastructure patterns through a pipeline-based composition model.

## Important Version Notes

### Crossplane 2.0.2 Constraints
- **Claims require cluster-scoped XRs**: Namespaced XRs cannot have claims in v2.0.2
- **Function versions matter**: Use verified, compatible function versions
- **String transforms need explicit types**: Format type is now required

## Key Features

### 1. Composition Functions (Pipeline Mode)

This demo uses composition functions in pipeline mode for maximum flexibility:

```yaml
spec:
  mode: Pipeline
  pipeline:
  - step: create-aws-resources
    functionRef:
      name: function-patch-and-transform
    input:
      apiVersion: pt.fn.crossplane.io/v1beta1
      kind: Resources
```

**Benefits:**
- Powerful and flexible resource composition
- Step-by-step pipeline execution for better debugging
- Reusable function libraries
- Ability to run complex logic

### 2. Resource Scoping

The XRD uses cluster scope (default) because claims require it in Crossplane 2.0.2:

```yaml
spec:
  # scope: Namespaced  # Not compatible with claims in v2.0.2
  # Cluster scope is the default
```

This enables:
- Multi-tenancy support
- Resource isolation per namespace
- Direct composition of namespaced resources
- Better security boundaries

### 3. Direct Kubernetes Resource Composition

Kubernetes resources are composed directly without wrappers:

```yaml
- name: service-config
  base:
    apiVersion: v1
    kind: ConfigMap
    metadata:
      namespace: default
```

### 4. Structured API Design

Clean separation of concerns in the API:

```yaml
spec:
  crossplane:           # Crossplane-specific configuration
    compositionRef:
      name: ...
    compositionUpdatePolicy: Automatic
  parameters:           # User-defined parameters
    serviceName: ...
    processingType: ...
```

## Composition Functions Used

### Core Functions (Verified Versions)

1. **function-patch-and-transform v0.8.0**: Advanced resource patching and transformation
2. **function-go-templating v0.10.0**: Complex templating scenarios
3. **function-auto-ready v0.5.0**: Automatic readiness detection

Note: function-conditional does not exist in the crossplane-contrib repository

### Pipeline Execution Flow

The composition pipeline executes sequentially:

```
Step 1: Create AWS Resources
  ├── SQS Queues
  ├── ECR Repository
  └── IAM Roles & Policies
       ↓
Step 2: Create Kubernetes Resources
  ├── ConfigMaps
  ├── Secrets
  ├── ServiceAccounts
  └── Deployments
       ↓
Step 3: Auto-detect Readiness
  └── Monitor all resources
```

## Architecture Patterns

### Resource Composition Pattern

Each service instance creates:
- **AWS Resources**: SQS queues, ECR repository, IAM roles
- **Kubernetes Resources**: Deployments, ConfigMaps, ServiceAccounts
- **Monitoring**: Automatic readiness detection

### Parameterization

Services are highly configurable through parameters:

```yaml
parameters:
  serviceName: order-processor
  processingType: order
  replicas: 3
  resources:
    cpu: "500m"
    memory: "1Gi"
  queueConfig:
    visibilityTimeout: 120
    enableDLQ: true
```

## Advanced Features

### Composition Revisions

Control composition updates with revision management:

```yaml
spec:
  crossplane:
    compositionUpdatePolicy: Manual
    compositionRevisionRef:
      name: xmessageprocessors.aws.v1.2.0
```

### Function Chaining

Chain multiple functions for complex scenarios:

```yaml
pipeline:
- step: validate
  functionRef:
    name: function-validation
- step: create
  functionRef:
    name: function-patch-and-transform
- step: configure
  functionRef:
    name: function-configuration
```

### Conditional Resources

Create resources based on conditions:

```yaml
- step: conditional-dlq
  functionRef:
    name: function-conditional
  input:
    condition: spec.parameters.queueConfig.enableDLQ
```

## Lessons Learned

### Key Gotchas

1. **IAM Resources are Global**: Don't add region patches to IAM resources (Role, Policy, RolePolicyAttachment)

2. **String Transform Types**: Always specify the type:
```yaml
transforms:
- type: string
  string:
    type: Format  # Required in v0.8.0+
    fmt: "%s-suffix"
```

3. **Provider CRDs**: Must wait for providers to be healthy before applying ProviderConfigs

4. **Function Availability**: Always verify function packages exist on the marketplace

5. **Shell Compatibility**: Use POSIX-compliant scripts for broader compatibility

## Best Practices

### 1. Function Design

- Keep functions focused on single responsibilities
- Use go-templating for complex logic
- Leverage patch-and-transform for simple transformations

### 2. Resource Naming

- Use consistent naming patterns
- Include service name in all resources
- Use labels for resource grouping

### 3. Error Handling

- Configure proper readiness checks
- Use validation functions
- Set appropriate timeouts

### 4. Security

- Use IRSA for AWS permissions
- Implement least-privilege IAM policies
- Encrypt sensitive data

## Debugging

### View Pipeline Status

```bash
# Check composition
kubectl describe composition xmessageprocessors.aws.demo.crossplane.io

# View XR status
kubectl describe xmessageprocessor order-processor

# Check function logs
kubectl logs -n crossplane-system deployment/function-patch-and-transform
```

### Common Issues

1. **Function not ready**: Wait for function installation
2. **Resource conflicts**: Check naming uniqueness
3. **Permission errors**: Verify IAM roles and policies
4. **Pipeline failures**: Check individual step outputs

### Testing Functions Locally

```bash
# Test function execution
crossplane function run function-patch-and-transform \
  --input test-input.yaml \
  --observed test-observed.yaml
```

## Performance Optimization

- **Parallel Execution**: Functions can run in parallel where dependencies allow
- **Resource Caching**: Function results are cached for efficiency
- **Direct Composition**: Reduces API overhead
- **Optimized Reconciliation**: Smart diffing and updates

## Extending the Pattern

### Adding New Resource Types

1. Update the composition pipeline
2. Add new function steps
3. Extend the XRD schema
4. Update claims

### Creating Custom Functions

```go
// Example custom function
func Run(req *fnv1beta1.RunFunctionRequest) (*fnv1beta1.RunFunctionResponse, error) {
    // Custom logic here
    return response, nil
}
```

## AWS Account Configuration

The composition includes hardcoded AWS account IDs that need updating:
- SQS Queue URLs
- IAM Role ARNs
- ECR Repository URIs

The setup script automatically detects and updates these values.

## Resources

- [Crossplane Documentation](https://docs.crossplane.io/latest/)
- [Composition Functions](https://docs.crossplane.io/latest/concepts/composition-functions/)
- [Function Marketplace](https://marketplace.upbound.io/functions)
- [Troubleshooting Guide](./TROUBLESHOOTING.md)