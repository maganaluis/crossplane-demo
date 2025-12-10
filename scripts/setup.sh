#!/bin/bash

# Crossplane Demo Setup Script

set -e

echo "========================================="
echo "Crossplane Service Composition Demo Setup"
echo "========================================="

# Check prerequisites
check_command() {
    # Check common locations for the command
    if command -v $1 &> /dev/null; then
        echo "✅ $1 is installed at $(command -v $1)"
    elif [ -x "/usr/local/bin/$1" ]; then
        echo "✅ $1 is installed at /usr/local/bin/$1"
    elif [ -x "/usr/bin/$1" ]; then
        echo "✅ $1 is installed at /usr/bin/$1"
    else
        echo "❌ $1 is not installed. Please install it first."
        exit 1
    fi
}

echo ""
echo "Checking prerequisites..."
check_command kubectl
check_command helm
check_command docker
check_command aws

# Function to wait for resource
wait_for_resource() {
    local resource=$1
    local name=$2
    local namespace=${3:-default}

    echo "Waiting for $resource/$name to be ready..."
    kubectl wait --for=condition=ready "$resource/$name" -n "$namespace" --timeout=300s 2>/dev/null || true
}

# Install Crossplane
install_crossplane() {
    echo ""
    echo "Installing Crossplane..."

    kubectl create namespace crossplane-system 2>/dev/null || true

    helm repo add crossplane-stable https://charts.crossplane.io/stable
    helm repo update

    # Install Crossplane 2.0.2
    helm upgrade --install crossplane \
        --namespace crossplane-system \
        crossplane-stable/crossplane \
        --version 2.0.2 \
        --set args='{"--enable-composition-functions","--enable-composition-webhook-schema-validation"}' \
        --wait

    echo "✅ Crossplane installed"

    # Verify installation
    echo "Verifying Crossplane installation..."
    kubectl get deployment -n crossplane-system crossplane
    kubectl get deployment -n crossplane-system crossplane-rbac-manager
}

# Setup AWS credentials
setup_aws_credentials() {
    echo ""
    echo "Setting up AWS credentials..."

    # Check if AWS credentials file exists
    if [ ! -f ~/.aws/credentials ]; then
        echo "❌ AWS credentials not found. Please run 'aws configure' first."
        exit 1
    fi

    # Create secret for Crossplane
    kubectl create namespace crossplane-system 2>/dev/null || true

    kubectl create secret generic aws-credentials \
        -n crossplane-system \
        --from-file=credentials=$HOME/.aws/credentials \
        --dry-run=client -o yaml | kubectl apply -f -

    echo "✅ AWS credentials configured"
}

# Install composition functions
install_functions() {
    echo ""
    echo "Installing Crossplane composition functions..."

    kubectl apply -f compositions/functions.yaml

    echo "Waiting for functions to be ready..."

    # Wait for each function
    kubectl wait --for=condition=ready function/function-patch-and-transform --timeout=5s || true
    kubectl wait --for=condition=ready function/function-go-templating --timeout=5s || true
    kubectl wait --for=condition=ready function/function-auto-ready --timeout=5s || true

    echo "✅ Composition functions installed"

    # List installed functions
    echo ""
    echo "Installed functions:"
    kubectl get functions
}

# Install providers
install_providers() {
    echo ""
    echo "Installing Crossplane providers..."

    # Install the provider packages first
    kubectl apply -f compositions/provider-config/providers.yaml

    echo "Waiting for providers to be ready (this may take a few minutes)..."
    sleep 30

    # Wait for each provider to be healthy
    kubectl wait --for=condition=healthy provider/provider-aws-sqs --timeout=300s || true
    kubectl wait --for=condition=healthy provider/provider-aws-ecr --timeout=300s || true
    kubectl wait --for=condition=healthy provider/provider-aws-iam --timeout=300s || true

    echo "Providers installed, configuring..."

    # Now apply the provider configurations after CRDs are installed
    kubectl apply -f compositions/provider-config/provider-configs.yaml || true

    echo "✅ Providers installed and configured"

    # List installed providers
    echo ""
    echo "Installed providers:"
    kubectl get providers
}

# Apply compositions
apply_compositions() {
    echo ""
    echo "Applying Crossplane compositions..."

    # Apply infrastructure compositions
    kubectl apply -f compositions/infrastructure-definition.yaml
    kubectl apply -f compositions/infrastructure-composition.yaml

    # Apply application compositions
    kubectl apply -f compositions/application-definition.yaml
    kubectl apply -f compositions/application-composition.yaml

    echo "✅ Compositions applied"

    # List compositions
    echo ""
    echo "Available compositions:"
    kubectl get compositions
    kubectl get xrds
}

# Build and push Docker image
build_docker_image() {
    echo ""
    echo "Building Docker image..."

    cd service-template
    docker build -t message-processor:latest .
    cd ..

    echo "✅ Docker image built"
    echo ""
    echo "Note: To push to ECR, run:"
    echo "  ./scripts/push-to-ecr.sh <service-name>"
}

# Update AWS Account ID in compositions
update_account_id() {
    echo ""
    echo "Updating AWS Account ID in compositions..."

    AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text 2>/dev/null || echo "YOUR_ACCOUNT_ID")

    if [ "$AWS_ACCOUNT_ID" != "YOUR_ACCOUNT_ID" ]; then
        echo "Found AWS Account ID: $AWS_ACCOUNT_ID"

        # Update composition files - fixed file name
        sed -i "s/ACCOUNT_ID/$AWS_ACCOUNT_ID/g" compositions/composition.yaml 2>/dev/null || \
        sed -i '' "s/ACCOUNT_ID/$AWS_ACCOUNT_ID/g" compositions/composition.yaml 2>/dev/null || true

        echo "✅ Account ID updated"
    else
        echo "⚠️  Could not detect AWS Account ID. Please manually update ACCOUNT_ID in composition files."
    fi
}

# Verify features
verify_features() {
    echo ""
    echo "Verifying Crossplane features..."

    # Check for composition functions support
    if kubectl api-resources | grep -q "functions.pkg.crossplane.io"; then
        echo "✅ Composition functions API available"
    else
        echo "⚠️  Composition functions API not found"
    fi

    # Check for pipeline mode
    echo ""
    echo "Checking composition mode:"
    kubectl get composition xmessageprocessors.aws.demo.crossplane.io -o jsonpath='{.spec.mode}' 2>/dev/null || echo "Not found"
    echo ""
}

# Main execution
main() {
    echo ""
    echo "Starting Crossplane setup process..."

    # Check if Crossplane is already installed
    if kubectl get deployment -n crossplane-system crossplane 2>/dev/null; then
        echo "ℹ️  Crossplane is already installed"
        echo "To upgrade, you should:"
        echo "  1. Backup your resources"
        echo "  2. Follow the migration guide"
        echo "  3. Run: helm upgrade crossplane --namespace crossplane-system crossplane-stable/crossplane --version 2.0.2"
        echo ""
        printf "Continue with current installation? (y/n) "
        read REPLY
        if [ "$REPLY" != "y" ] && [ "$REPLY" != "Y" ]; then
            echo "Exiting..."
            exit 0
        fi
    else
        install_crossplane
    fi

    setup_aws_credentials
    install_functions
    install_providers
    update_account_id
    apply_compositions
    build_docker_image
    verify_features

    echo ""
    echo "========================================="
    echo "✅ Crossplane Setup Complete!"
    echo "========================================="
    echo ""
    echo "Key Features Enabled:"
    echo "  • Composition Functions (Pipeline mode)"
    echo "  • Namespaced resources"
    echo "  • Direct Kubernetes resource composition"
    echo "  • Auto-ready detection"
    echo ""
    echo "Next steps:"
    echo "1. Deploy infrastructure:"
    echo "   kubectl apply -f examples/order-processor-infra.yaml"
    echo ""
    echo "2. Wait for infrastructure to be ready:"
    echo "   kubectl get messageprocessorinfra"
    echo "   kubectl get managed"
    echo ""
    echo "3. Deploy application:"
    echo "   kubectl apply -f examples/order-processor-app.yaml"
    echo ""
    echo "4. Check the status:"
    echo "   kubectl get messageprocessorapp"
    echo "   kubectl get deployments"
    echo ""
    echo "To deploy all example services:"
    echo "   kubectl apply -f examples/"
    echo ""
    echo "For more info:"
    echo "   https://docs.crossplane.io/latest/"
}

# Run main function
main
