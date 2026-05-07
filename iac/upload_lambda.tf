resource "aws_cloudwatch_log_group" "upload_logs" {
  name              = "/aws/lambda/${var.project_name}-upload"
  retention_in_days = 14
}

#  LAMBDA UPLOAD
resource "aws_lambda_function" "upload_lambda" {
  filename      = "upload.zip" 
  function_name = "${var.project_name}-upload"
  role          = aws_iam_role.upload_role.arn
  handler       = "index.handler"
  runtime       = "nodejs20.x"

  memory_size = 256
  timeout     = 30

  vpc_config {
    subnet_ids         = [aws_subnet.private_a.id, aws_subnet.private_b.id]
    security_group_ids = [aws_security_group.upload_lambda_sg.id]
  }

  environment {
    variables = {
      S3_BUCKET     = aws_s3_bucket.images.id
      UPLOAD_PREFIX = "uploads/"
    }
  }

  depends_on = [aws_cloudwatch_log_group.upload_logs]
}