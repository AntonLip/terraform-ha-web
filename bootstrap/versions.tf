# Минимальная версия Terraform — нужна для современного синтаксиса (optional attrs, moved blocks и т.д.)
terraform {
  required_version = ">= 1.5.0"

  # Bootstrap хранит state ЛОКАЛЬНО: S3-бакет ещё не существует, remote backend создаст chicken-and-egg.
  # После apply state остаётся в bootstrap/terraform.tfstate — не удаляйте его бездумно.

  required_providers {
    aws = {
      source  = "hashicorp/aws" # официальный провайдер из registry.terraform.io
      version = "~> 5.0"        # мажорная ветка 5.x совместима с основным проектом
    }
  }
}
