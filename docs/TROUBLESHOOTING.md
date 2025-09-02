# Troubleshooting Guide

## Common Issues and Solutions

### 1. kubectl Not Found

**Error:**
```
❌ kubectl is not installed. Please install it first.
```

**Solution:**
The script checks multiple locations. If kubectl is installed at a non-standard location:
- Add it to your PATH: `export PATH=$PATH:/usr/local/bin`
- Or create a symlink: `sudo ln -s /usr/local/bin/kubectl /usr/bin/kubectl`

### 2. Function Package Not Found

**Error:**
```
cannot unpack package: failed to fetch package digest from remote: 
404 Not Found: function-conditional
```

**Solution:**
This function doesn't exist. We only use these verified functions:
- `function-patch-and-transform`
- `function-go-templating`  
- `function-auto-ready`

If you see this error, remove the non-existent function:
```bash
kubectl delete function function-conditional
```

### 3. CRD Not Found

**Error:**
```
resource mapping not found for name: "order-processor" namespace: "default" 
from "examples/order-processor.yaml": no matches for kind "MessageProcessor"
```

**Solution:**
The XRD hasn't been applied. Run:
```bash
kubectl apply -f compositions/definition.yaml
kubectl apply -f compositions/composition.yaml
```

### 4. Invalid XRD Scope

**Error:**
```
The CompositeResourceDefinition "xmessageprocessors.demo.crossplane.io" is invalid: 
spec: Invalid value: "object": Only LegacyCluster composite resources can offer claims
```

**Solution:**
In Crossplane 2.0.2, namespaced XRs cannot have claims. The XRD must be cluster-scoped (default). 
Remove the `scope: Namespaced` field from definition.yaml.

### 5. String Transform Error

**Error:**
```
invalid Function input: resources[0].patches[0].transforms[0].string.type: 
Required value: string transform type is required
```

**Solution:**
Function-patch-and-transform v0.8.0 requires explicit transform types. All string transforms need:
```yaml
transforms:
- type: string
  string:
    type: Format  # This was missing
    fmt: "%s-suffix"
```

### 6. IAM Region Error

**Error:**
```
cannot apply composed resource "iam-policy": 
.spec.forProvider.region: field not declared in schema
```

**Solution:**
IAM is a global AWS service and doesn't have a region field. Remove region patches from IAM resources:
- Role
- Policy
- RolePolicyAttachment

### 7. ProviderConfig Not Found

**Error:**
```
resource mapping not found for name: "default" namespace: "" 
from "compositions/provider-config/providers.yaml": 
no matches for kind "ProviderConfig" in version "aws.upbound.io/v1beta1"
```

**Solution:**
Provider CRDs aren't installed yet. Wait for providers to be healthy first:
```bash
kubectl wait --for=condition=healthy provider/provider-aws-sqs --timeout=300s
kubectl wait --for=condition=healthy provider/provider-aws-ecr --timeout=300s
kubectl wait --for=condition=healthy provider/provider-aws-iam --timeout=300s

# Then apply provider configs
kubectl apply -f compositions/provider-config/provider-configs.yaml
```

### 8. Shell Compatibility Issues

**Error:**
```
scripts/setup.sh: 223: read: Illegal option -n
```

**Solution:**
The script uses POSIX-compliant syntax. If you still have issues, ensure you're using bash:
```bash
bash scripts/setup.sh
```

### 9. Function Timeout

**Error:**
```
error: timed out waiting for the condition on functions/function-patch-and-transform
```

**Note:**
This is often a false positive. The functions may actually be ready. Check with:
```bash
kubectl get functions
```

If they show as HEALTHY, you can continue.

### 10. AWS Account ID Not Updated

**Error:**
```
cannot create resource: AccessDenied: User: arn:aws:iam::YOUR_ACCOUNT_ID:...
```

**Solution:**
Update the AWS account ID in composition.yaml:
```bash
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
sed -i "s/YOUR_ACCOUNT_ID/$AWS_ACCOUNT_ID/g" compositions/composition.yaml
```

### 11. Resources Not Creating

**Symptom:**
```bash
kubectl get managed
# No resources found
```

**Debug Steps:**
1. Check XR status:
```bash
kubectl get xmessageprocessor
kubectl describe xmessageprocessor <name>
```

2. Check composition events:
```bash
kubectl describe composition xmessageprocessors.aws.demo.crossplane.io
```

3. Check function logs:
```bash
kubectl logs -n crossplane-system deployment/crossplane
```

### 12. Deployment Not Ready

**Symptom:**
Deployment shows 0/N ready pods

**Common Causes:**
1. **ECR repository not created yet** - Wait for ECR to be ready
2. **Image not pushed** - Run `./scripts/push-to-ecr.sh <service-name>`
3. **IAM role issues** - Check ServiceAccount annotations

### 13. Queue URL Not Available

**Symptom:**
Secret has empty QUEUE_URL

**Solution:**
Wait for the SQS queue to be fully created:
```bash
kubectl wait --for=condition=ready queue.sqs/order-processor-queue --timeout=300s
```

## Debugging Commands

### Check Overall Health
```bash
# Crossplane status
kubectl get providers
kubectl get functions
kubectl get compositions
kubectl get xrds

# Service status
kubectl get messageprocessors
kubectl get xmessageprocessor
kubectl get managed
```

### View Logs
```bash
# Crossplane logs
kubectl logs -n crossplane-system deployment/crossplane -f

# Provider logs
kubectl logs -n crossplane-system deployment/provider-aws-sqs -f

# Function logs
kubectl logs -n crossplane-system deployment/function-patch-and-transform -f
```

### Check Events
```bash
# All events
kubectl get events --sort-by='.lastTimestamp'

# Events for specific resource
kubectl describe messageprocessor order-processor
```

### Validate Composition
```bash
# Check composition syntax
kubectl explain composition.spec.pipeline

# Test function locally (requires Crossplane CLI)
crossplane beta render xr.yaml composition.yaml functions.yaml
```

## Clean Slate Reset

If things are really broken, start fresh:

```bash
# Delete all claims
kubectl delete messageprocessors --all

# Delete composition and XRD
kubectl delete composition xmessageprocessors.aws.demo.crossplane.io
kubectl delete xrd xmessageprocessors.demo.crossplane.io

# Delete functions
kubectl delete functions --all

# Delete providers
kubectl delete providers --all

# Re-run setup
./scripts/setup.sh
```

## Getting Help

1. Check Crossplane logs for detailed errors
2. Use `kubectl describe` on failing resources
3. Check the Events section of resources
4. Verify all prerequisites are installed correctly
5. Ensure AWS credentials are valid

## Useful References

- [Crossplane Troubleshooting](https://docs.crossplane.io/latest/troubleshoot/)
- [Composition Functions Debugging](https://docs.crossplane.io/latest/concepts/composition-functions/#debugging)
- [Provider AWS Documentation](https://marketplace.upbound.io/providers/upbound/provider-aws)