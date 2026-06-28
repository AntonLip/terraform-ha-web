# Подключаемся к AWS; region и profile берём из variables
provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile

  # default_tags автоматически навешиваются на все создаваемые ресурсы
  default_tags {
    tags = {
      Project = var.project_tag
      Managed = "terraform"
      Purpose = "terraform-state-bootstrap"
    }
  }
}

# --- S3: хранилище файлов terraform.tfstate ---

resource "aws_s3_bucket" "terraform_state" {
  # bucket = имя контейнера; должно быть уникальным глобально
  bucket = var.state_bucket_name
}

resource "aws_s3_bucket_versioning" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id # привязка к конкретному бакету

  versioning_configuration {
    # Версионирование: можно откатиться к предыдущему state после ошибочного apply
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id

  rule {
    apply_server_side_encryption_by_default {
      # SSE-S3 (AES256) — шифрование state at rest без отдельного KMS-ключа
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id

  # State содержит секреты и ARN — блокируем любой публичный доступ
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# --- DynamoDB: блокировки state при параллельных terraform apply ---

resource "aws_dynamodb_table" "terraform_locks" {
  name         = var.dynamodb_table_name
  billing_mode = "PAY_PER_REQUEST" # для лабы дешевле, чем provisioned capacity
  hash_key     = "LockID"          # Terraform пишет сюда ID блокировки

  attribute {
    name = "LockID"
    type = "S" # строковый ключ
  }
}
