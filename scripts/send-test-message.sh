#!/bin/bash

# Send test messages to SQS queues

set -e

SERVICE_NAME=${1:-"order-processor"}
MESSAGE_TYPE=${2:-"order"}
AWS_REGION=${AWS_REGION:-"us-east-1"}

# Get queue URL
QUEUE_URL=$(aws sqs get-queue-url --queue-name "${SERVICE_NAME}-queue" --region $AWS_REGION --query QueueUrl --output text)

if [ -z "$QUEUE_URL" ]; then
    echo "❌ Queue not found: ${SERVICE_NAME}-queue"
    exit 1
fi

echo "Sending test message to: $QUEUE_URL"

# Create message based on type
case $MESSAGE_TYPE in
    order)
        MESSAGE='{
            "order_id": "ORD-'$(date +%s)'",
            "customer_id": "CUST-123",
            "items": [
                {"sku": "PROD-001", "quantity": 2, "price": 29.99},
                {"sku": "PROD-002", "quantity": 1, "price": 49.99}
            ],
            "total": 109.97
        }'
        ;;
    payment)
        MESSAGE='{
            "payment_id": "PAY-'$(date +%s)'",
            "order_id": "ORD-123",
            "amount": 109.97,
            "currency": "USD",
            "method": "credit_card"
        }'
        ;;
    inventory)
        MESSAGE='{
            "sku": "PROD-'$(date +%s)'",
            "quantity": 100,
            "action": "update",
            "warehouse": "WH-001"
        }'
        ;;
    notification)
        MESSAGE='{
            "recipient": "user@example.com",
            "type": "order_confirmation",
            "content": "Your order has been confirmed!",
            "order_id": "ORD-'$(date +%s)'"
        }'
        ;;
    *)
        MESSAGE='{
            "message": "Test message",
            "timestamp": "'$(date -Iseconds)'",
            "type": "'$MESSAGE_TYPE'"
        }'
        ;;
esac

# Send message to SQS
aws sqs send-message \
    --queue-url "$QUEUE_URL" \
    --message-body "$MESSAGE" \
    --region $AWS_REGION

echo "-> Message sent successfully"
echo "Message body: $MESSAGE"
