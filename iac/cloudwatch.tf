resource "aws_sns_topic" "alerts" {
  name = "${var.project_name}-${var.environment}-alerts-topic"
}

resource "aws_sns_topic" "dlq_alarm" {
  name = "dlq_alarm-${var.environment}-topic"
}

resource "aws_cloudwatch_metric_alarm" "dlq_messages_alarm" {
  alarm_name          = "${var.project_name}-${var.environment}-dlq-messages-alarm"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  namespace           = "AWS/SQS"
  period              = "60" 
  statistic           = "Sum"
  threshold           = "0"  
  alarm_description   = "Esta alarma se dispara si hay mensajes en la cola de errores (DLQ)"

  dimensions = {
    QueueName = aws_sqs_queue.image_dlq.name
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
}