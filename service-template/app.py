#!/usr/bin/env python3
"""
Generic SQS Message Processor Service

This service template can be configured via environment variables to process
different types of messages from SQS queues. It demonstrates how a single
service pattern can be reused for multiple use cases.
"""

import json
import logging
import os
import signal
import sys
import time
from typing import Dict, Any, Optional
import boto3
from botocore.exceptions import ClientError

# Configure logging
logging.basicConfig(
    level=os.getenv('LOG_LEVEL', 'INFO'),
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


class MessageProcessor:
    """Generic message processor that can be configured for different use cases"""
    
    def __init__(self):
        self.service_name = os.getenv('SERVICE_NAME', 'generic-processor')
        self.queue_url = os.getenv('QUEUE_URL')
        self.region = os.getenv('AWS_REGION', 'us-east-1')
        self.processing_type = os.getenv('PROCESSING_TYPE', 'default')
        self.batch_size = int(os.getenv('BATCH_SIZE', '10'))
        self.visibility_timeout = int(os.getenv('VISIBILITY_TIMEOUT', '60'))
        self.wait_time = int(os.getenv('WAIT_TIME_SECONDS', '20'))
        
        if not self.queue_url:
            raise ValueError("QUEUE_URL environment variable is required")
        
        self.sqs = boto3.client('sqs', region_name=self.region)
        self.running = True
        self.metrics = {
            'messages_processed': 0,
            'messages_failed': 0,
            'processing_time_total': 0
        }
        
        logger.info(f"Initialized {self.service_name} processor")
        logger.info(f"Processing type: {self.processing_type}")
        logger.info(f"Queue URL: {self.queue_url}")
    
    def process_message(self, message: Dict[str, Any]) -> bool:
        """
        Process a single message based on the configured processing type.
        This method can be customized based on SERVICE_NAME or PROCESSING_TYPE.
        """
        try:
            body = json.loads(message.get('Body', '{}'))
            message_id = message.get('MessageId')
            
            logger.info(f"Processing message {message_id} with type {self.processing_type}")
            
            # Different processing logic based on configuration
            if self.processing_type == 'order':
                return self._process_order(body)
            elif self.processing_type == 'payment':
                return self._process_payment(body)
            elif self.processing_type == 'inventory':
                return self._process_inventory(body)
            elif self.processing_type == 'notification':
                return self._process_notification(body)
            else:
                return self._process_default(body)
                
        except json.JSONDecodeError as e:
            logger.error(f"Invalid JSON in message: {e}")
            return False
        except Exception as e:
            logger.error(f"Error processing message: {e}", exc_info=True)
            return False
    
    def _process_order(self, data: Dict[str, Any]) -> bool:
        """Process order messages"""
        order_id = data.get('order_id')
        customer_id = data.get('customer_id')
        items = data.get('items', [])
        
        logger.info(f"Processing order {order_id} for customer {customer_id}")
        logger.info(f"Order contains {len(items)} items")
        
        # Simulate order processing
        time.sleep(0.5)
        
        # Here you would typically:
        # - Validate order
        # - Check inventory
        # - Calculate pricing
        # - Update database
        
        logger.info(f"Successfully processed order {order_id}")
        return True
    
    def _process_payment(self, data: Dict[str, Any]) -> bool:
        """Process payment messages"""
        payment_id = data.get('payment_id')
        amount = data.get('amount')
        currency = data.get('currency', 'USD')
        
        logger.info(f"Processing payment {payment_id} for {amount} {currency}")
        
        # Simulate payment processing
        time.sleep(0.3)
        
        # Here you would typically:
        # - Validate payment details
        # - Process with payment gateway
        # - Update transaction records
        
        logger.info(f"Successfully processed payment {payment_id}")
        return True
    
    def _process_inventory(self, data: Dict[str, Any]) -> bool:
        """Process inventory messages"""
        sku = data.get('sku')
        quantity = data.get('quantity')
        action = data.get('action', 'update')
        
        logger.info(f"Processing inventory {action} for SKU {sku}, quantity: {quantity}")
        
        # Simulate inventory processing
        time.sleep(0.2)
        
        # Here you would typically:
        # - Update inventory levels
        # - Check reorder points
        # - Trigger restocking if needed
        
        logger.info(f"Successfully processed inventory update for {sku}")
        return True
    
    def _process_notification(self, data: Dict[str, Any]) -> bool:
        """Process notification messages"""
        recipient = data.get('recipient')
        notification_type = data.get('type')
        content = data.get('content')
        
        logger.info(f"Processing {notification_type} notification for {recipient}")
        
        # Simulate notification processing
        time.sleep(0.1)
        
        # Here you would typically:
        # - Format notification
        # - Send via appropriate channel (email, SMS, push)
        # - Log delivery status
        
        logger.info(f"Successfully sent notification to {recipient}")
        return True
    
    def _process_default(self, data: Dict[str, Any]) -> bool:
        """Default message processing"""
        logger.info(f"Processing message with default handler: {data}")
        
        # Generic processing logic
        time.sleep(0.2)
        
        logger.info("Successfully processed message with default handler")
        return True
    
    def poll_messages(self):
        """Continuously poll SQS for messages"""
        logger.info(f"Starting to poll messages from queue")
        
        while self.running:
            try:
                # Receive messages from SQS
                response = self.sqs.receive_message(
                    QueueUrl=self.queue_url,
                    MaxNumberOfMessages=self.batch_size,
                    WaitTimeSeconds=self.wait_time,
                    VisibilityTimeout=self.visibility_timeout,
                    MessageAttributeNames=['All']
                )
                
                messages = response.get('Messages', [])
                
                if messages:
                    logger.info(f"Received {len(messages)} messages")
                    
                    for message in messages:
                        start_time = time.time()
                        success = self.process_message(message)
                        processing_time = time.time() - start_time
                        
                        if success:
                            # Delete message from queue
                            try:
                                self.sqs.delete_message(
                                    QueueUrl=self.queue_url,
                                    ReceiptHandle=message['ReceiptHandle']
                                )
                                self.metrics['messages_processed'] += 1
                                self.metrics['processing_time_total'] += processing_time
                                logger.debug(f"Deleted message {message['MessageId']}")
                            except ClientError as e:
                                logger.error(f"Failed to delete message: {e}")
                        else:
                            self.metrics['messages_failed'] += 1
                            logger.warning("Message processing failed, will retry after visibility timeout")
                
            except ClientError as e:
                logger.error(f"Error polling messages: {e}")
                time.sleep(5)
            except Exception as e:
                logger.error(f"Unexpected error: {e}", exc_info=True)
                time.sleep(5)
    
    def get_metrics(self) -> Dict[str, Any]:
        """Return current metrics"""
        avg_processing_time = 0
        if self.metrics['messages_processed'] > 0:
            avg_processing_time = self.metrics['processing_time_total'] / self.metrics['messages_processed']
        
        return {
            'service_name': self.service_name,
            'messages_processed': self.metrics['messages_processed'],
            'messages_failed': self.metrics['messages_failed'],
            'average_processing_time': avg_processing_time,
            'queue_url': self.queue_url
        }
    
    def shutdown(self):
        """Gracefully shutdown the processor"""
        logger.info("Shutting down processor...")
        self.running = False
        logger.info(f"Final metrics: {self.get_metrics()}")


def main():
    """Main entry point"""
    processor = MessageProcessor()
    
    # Handle shutdown signals
    def signal_handler(signum, frame):
        logger.info(f"Received signal {signum}")
        processor.shutdown()
        sys.exit(0)
    
    signal.signal(signal.SIGINT, signal_handler)
    signal.signal(signal.SIGTERM, signal_handler)
    
    # Start processing
    try:
        processor.poll_messages()
    except KeyboardInterrupt:
        processor.shutdown()
    except Exception as e:
        logger.error(f"Fatal error: {e}", exc_info=True)
        sys.exit(1)


if __name__ == "__main__":
    main()