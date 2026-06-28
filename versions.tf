# Блок terraform задаёт версии инструментов и конфигурацию backend
terraform {
  # Terraform 1.5+ — поддержка import blocks, optional attributes и т.д.
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws" # провайдер для EC2, VPC, ALB, ASG и др.
      version = "~> 5.0"        # фиксируем мажорную ветку, патчи подтягиваются автоматически
    }
  }

  # Remote backend: state хранится в S3, блокировки — в DynamoDB (создаются bootstrap/)
  # Параметры bucket/key/region передаются при init: terraform init -backend-config=backend.hcl
  backend "s3" {}
}
