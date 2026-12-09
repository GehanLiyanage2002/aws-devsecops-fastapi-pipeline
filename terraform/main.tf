variable "aws_region" {
  default = "ap-southeast-2"
}

variable "project_name" {
  default = "devsecops-fastapi"
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# 1. Amazon ECR Repository (Immutable SHA tags + Scan-on-Push)
resource "aws_ecr_repository" "app" {
  name                 = var.project_name
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}

# 2. AWS SSM Parameter Store (Standard Tier SecureString = $0 Always Free)
resource "aws_ssm_parameter" "api_key" {
  name        = "/${var.project_name}/app-api-key"
  description = "Runtime API key injected into ECS Fargate container"
  type        = "SecureString"
  value       = "prod_sec_9f8a7b6c5d4e3f2a1"
}

# 3. CloudWatch Log Group (5 GB Always Free)
resource "aws_cloudwatch_log_group" "ecs_logs" {
  name              = "/ecs/${var.project_name}"
  retention_in_days = 7
}

# 4. Least-Privilege IAM Execution Role for ECS Fargate
resource "aws_iam_role" "ecs_execution_role" {
  name = "${var.project_name}-ecs-exec-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_exec_standard" {
  role       = aws_iam_role.ecs_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "ssm_read_only" {
  name = "${var.project_name}-ssm-read"
  role = aws_iam_role.ecs_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["ssm:GetParameters"]
      Resource = [aws_ssm_parameter.api_key.arn]
    }]
  })
}

# 5. Security Group (Explicitly allows only FastAPI Port 8000 & outbound HTTPS)
resource "aws_security_group" "ecs_sg" {
  name        = "${var.project_name}-sg"
  description = "Allow inbound HTTP traffic on FastAPI port 8000"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "Public FastAPI Demo Endpoint"
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    # trivy:ignore:AVD-AWS-0107 Intentional public HTTP API endpoint for demo
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Outbound HTTPS to Amazon ECR and SSM endpoints"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    # trivy:ignore:AVD-AWS-0104 Required for Fargate image pulls without NAT Gateway
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# 6. Amazon ECS Cluster & Fargate Service (0.25 vCPU / 0.5 GB RAM)
resource "aws_ecs_cluster" "main" {
  name = "${var.project_name}-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}

resource "aws_ecs_task_definition" "app" {
  family                   = var.project_name
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.ecs_execution_role.arn

  container_definitions = jsonencode([{
    name      = "fastapi-app"
    image     = "${aws_ecr_repository.app.repository_url}:bootstrap"
    essential = true
    portMappings = [{
      containerPort = 8000
      protocol      = "tcp"
    }]
    environment = [
      { name = "APP_ENV", value = "aws-ecs-fargate" }
    ]
    secrets = [{
      name      = "APP_API_KEY"
      valueFrom = aws_ssm_parameter.api_key.arn
    }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.ecs_logs.name
        "awslogs-region"        = var.aws_region
        "awslogs-stream-prefix" = "ecs"
      }
    }
  }])
}

resource "aws_ecs_service" "app" {
  name            = "${var.project_name}-service"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.app.arn
  desired_count   = 1
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = data.aws_subnets.default.ids
    security_groups  = [aws_security_group.ecs_sg.id]
    assign_public_ip = true
  }

  lifecycle {
    ignore_changes = [task_definition]
  }
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}