#  SG UPLOAD LAMBDA
resource "aws_security_group" "sg_upload" {
  name        = "${var.project_name}-sg-upload-lambda"
  vpc_id      = aws_vpc.main.id

  # Outbound: Solo puerto 443 para S3 y SQS
  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.project_name}-sg-upload-lambda" }
}

# SG CROP LAMBDA
resource "aws_security_group" "sg_crop" {
  name        = "${var.project_name}-sg-crop-lambda"
  vpc_id      = aws_vpc.main.id

  # Outbound: Solo puerto 443 para S3 y SQS
  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.project_name}-sg-crop-lambda" }
}

# 3. SG SQS ENDPOINT
resource "aws_security_group" "vpce_sqs" {
  name        = "${var.project_name}-sg-vpce-sqs"
  vpc_id      = aws_vpc.main.id

  # Inbound: Permitir desde AMBOS Security Groups de Lambdas
  ingress {
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [
      aws_security_group.sg_upload.id,
      aws_security_group.sg_crop.id
    ]
  }

  tags = { Name = "${var.project_name}-sg-vpce-sqs" }
}