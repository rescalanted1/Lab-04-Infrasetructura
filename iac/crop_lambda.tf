# LOG GROUP 
resource "aws_cloudwatch_log_group" "crop_logs" {
  name              = "/aws/lambda/${var.project_name}-crop"
  retention_in_days = 14
}

# FUNCIÓN LAMBDA
resource "aws_lambda_function" "crop_lambda" {
  filename      = "crop.zip" 
  function_name = "${var.project_name}-crop"
  role          = aws_iam_role.crop_role.arn
  handler       = "index.handler"
  runtime       = "nodejs20.x"

  memory_size = 512
  timeout     = 60

  vpc_config {
    subnet_ids         = [aws_subnet.private_a.id, aws_subnet.private_b.id]
    security_group_ids = [aws_security_group.crop_lambda_sg.id]
  }

  environment {
    variables = {
      S3_BUCKET        = aws_s3_bucket.images.id
      PROCESSED_PREFIX = "processed/"
    }
  }

  depends_on = [aws_cloudwatch_log_group.crop_logs]
}

# TRIGGER
resource "aws_lambda_event_source_mapping" "sqs_trigger" {
  event_source_arn        = aws_sqs_queue.image_queue.arn
  function_name           = aws_lambda_function.crop_lambda.arn
  batch_size              = 5
  function_response_types = ["ReportBatchItemFailures"] 
}