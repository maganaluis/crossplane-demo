#!/bin/bash

# Interactive demo script

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_header() {
    echo ""
    echo -e "${BLUE}=========================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}=========================================${NC}"
    echo ""
}

print_success() {
    echo -e "${GREEN}-> $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

wait_for_key() {
    echo ""
    echo -e "${YELLOW}Press any key to continue...${NC}"
    read -n 1 -s
    echo ""
}

# Demo scenarios
scenario_1() {
    print_header "Scenario 1: Deploy a Single Service"

    echo "In this scenario, we'll deploy a single order processing service."
    echo "Notice how we only need to define minimal configuration!"
    echo ""

    echo "Here's the entire configuration needed:"
    echo ""
    cat examples/order-processor.yaml

    wait_for_key

    echo "Applying the order processor..."
    kubectl apply -f examples/order-processor.yaml

    print_success "Order processor deployed!"
    echo ""
    echo "This single YAML file created:"
    echo "  • SQS Queue with DLQ"
    echo "  • ECR Repository"
    echo "  • IAM Role and Policy"
    echo "  • Kubernetes Deployment"
    echo "  • ConfigMaps and Secrets"
    echo ""

    echo "Check the resources:"
    kubectl get messageprocessors
    echo ""
    kubectl get managed | grep order-processor
}

scenario_2() {
    print_header "Scenario 2: Deploy Multiple Services"

    echo "Now let's deploy multiple services with different configurations."
    echo "Each service uses the same pattern but with different settings."
    echo ""

    echo "Deploying payment processor..."
    kubectl apply -f examples/payment-processor.yaml
    print_success "Payment processor deployed!"

    echo ""
    echo "Deploying inventory processor..."
    kubectl apply -f examples/inventory-processor.yaml
    print_success "Inventory processor deployed!"

    echo ""
    echo "Deploying notification processor..."
    kubectl apply -f examples/notification-processor.yaml
    print_success "Notification processor deployed!"

    echo ""
    echo "All services deployed! Check the status:"
    kubectl get messageprocessors
    echo ""

    echo "Notice how each service has:"
    echo "  • Different replica counts"
    echo "  • Different resource limits"
    echo "  • Different queue configurations"
    echo "  • But all follow the same pattern!"
}

scenario_3() {
    print_header "Scenario 3: Compare with Traditional Approach"

    echo "Let's compare the Crossplane approach with traditional methods:"
    echo ""

    echo -e "${RED}Traditional Approach:${NC}"
    echo "  • Terraform modules: ~200 lines per service"
    echo "  • Helm charts: ~150 lines per service"
    echo "  • CI/CD pipelines: ~100 lines per service"
    echo "  • Total: ~450 lines × 4 services = 1,800 lines"
    echo ""

    echo -e "${GREEN}Crossplane Approach:${NC}"
    echo "  • Composition: ~400 lines (written once)"
    echo "  • Per service: ~20 lines"
    echo "  • Total: 400 + (20 × 4) = 480 lines"
    echo ""

    echo -e "${GREEN}That's a 73% reduction in code!${NC}"
    echo ""

    echo "Plus additional benefits:"
    echo "  -> Consistent patterns across all services"
    echo "  -> Self-service for developers"
    echo "  -> GitOps friendly"
    echo "  -> Built-in drift detection"
    echo "  -> Unified control plane"
}

scenario_4() {
    print_header "Scenario 4: Send Test Messages"

    echo "Let's send test messages to our services..."
    echo ""

    services=("order-processor" "payment-processor" "inventory-processor" "notification-processor")
    types=("order" "payment" "inventory" "notification")

    for i in ${!services[@]}; do
        service=${services[$i]}
        type=${types[$i]}

        echo "Sending $type message to $service..."
        ./scripts/send-test-message.sh "$service" "$type" 2>/dev/null || print_warning "Queue might not be ready yet"
    done

    echo ""
    print_success "Test messages sent!"
    echo ""
    echo "Check the logs to see processing:"
    echo "  kubectl logs -l app=order-processor"
}

scenario_5() {
    print_header "Scenario 5: Update All Services"

    echo "One of the most powerful features of Crossplane compositions"
    echo "is the ability to update all services by modifying the composition."
    echo ""

    echo "For example, to add CloudWatch metrics to ALL services:"
    echo "  1. Update the composition.yaml to include CloudWatch resources"
    echo "  2. All existing services automatically get the update"
    echo ""

    echo "To change default resource limits for new services:"
    echo "  1. Update the defaults in definition.yaml"
    echo "  2. New services will use the updated defaults"
    echo ""

    echo "This ensures consistency and reduces maintenance overhead!"
}

cleanup() {
    print_header "Cleanup"

    echo "Do you want to delete all deployed services? (y/n)"
    read -n 1 response
    echo ""

    if [ "$response" == "y" ]; then
        echo "Deleting all services..."
        kubectl delete messageprocessors --all
        print_success "All services deleted!"
    else
        print_warning "Cleanup skipped"
    fi
}

# Main menu
main() {
    while true; do
        print_header "Crossplane Service Composition Demo"

        echo "Select a demo scenario:"
        echo ""
        echo "  1) Deploy a single service"
        echo "  2) Deploy multiple services"
        echo "  3) Compare with traditional approach"
        echo "  4) Send test messages"
        echo "  5) Update all services (explanation)"
        echo "  6) Cleanup resources"
        echo "  0) Exit"
        echo ""

        echo -n "Enter your choice: "
        read choice

        case $choice in
            1) scenario_1; wait_for_key ;;
            2) scenario_2; wait_for_key ;;
            3) scenario_3; wait_for_key ;;
            4) scenario_4; wait_for_key ;;
            5) scenario_5; wait_for_key ;;
            6) cleanup; wait_for_key ;;
            0) echo "Goodbye!"; exit 0 ;;
            *) print_error "Invalid choice" ;;
        esac
    done
}

# Run main menu
main
