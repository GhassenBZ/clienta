resource "aws_security_group" "frontend" {
  name        = "vikunja-frontend-sg"
  description = "Security group for frontend Auto Scaling instances"
  vpc_id      = var.vpc_id

  ingress {
    description = "Allow HTTP from public ALB subnet addresses"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = var.public_subnet_cidrs
  }

  egress {
    description = "Proxy API and CalDAV requests to the internal ALB subnets"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = var.private_app_subnet_cidrs
  }

  egress {
    description     = "Download application artifacts from the S3 gateway endpoint"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    prefix_list_ids = [var.s3_prefix_list_id]
  }

  egress {
    description = "Deliver logs to the private CloudWatch Logs endpoint subnet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = var.private_app_subnet_cidrs
  }

  tags = {
    Name    = "vikunja-frontend-sg"
    Project = "vikunja"
  }
}

resource "aws_security_group" "backend" {
  name        = "vikunja-backend-sg"
  description = "Security group for Vikunja API Auto Scaling instances"
  vpc_id      = var.vpc_id

  ingress {
    description = "Allow API traffic from internal ALB addresses in frontend subnets"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = var.private_app_subnet_cidrs
  }

  egress {
    description     = "Access Vikunja upload and runtime objects through the S3 gateway endpoint"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    prefix_list_ids = [var.s3_prefix_list_id]
  }

  egress {
    description = "Deliver logs to the private CloudWatch Logs endpoint subnet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = var.private_app_subnet_cidrs
  }

  egress {
    description = "Connect to MySQL only in private data subnets"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = var.private_data_subnet_cidrs
  }

  tags = {
    Name    = "vikunja-backend-sg"
    Project = "vikunja"
  }
}

resource "aws_security_group" "rds" {
  name        = "vikunja-rds-sg"
  description = "Allow MySQL access only from the Vikunja API security group"
  vpc_id      = var.vpc_id

  ingress {
    description = "MySQL only from backend subnet addresses"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = var.private_backend_subnet_cidrs
  }

  egress = []

  tags = {
    Name    = "vikunja-rds-sg"
    Project = "vikunja"
  }
}
