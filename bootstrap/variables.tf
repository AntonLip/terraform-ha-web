# Регион, где будут жить S3-бакет и DynamoDB-таблица для state
variable "aws_region" {
  type    = string
  default = "us-west-1"
}

# Именованный профиль из ~/.aws/credentials — удобно для лабораторных аккаунтов
variable "aws_profile" {
  type    = string
  default = "default"
}

# Имя S3-бакета должно быть глобально уникальным во всём AWS
variable "state_bucket_name" {
  type        = string
  description = "Уникальное имя бакета, например devops-tf-state"
}

# Имя таблицы DynamoDB для pessimistic locking (terraform plan/apply блокируют друг друга)
variable "dynamodb_table_name" {
  type    = string
  default = "devops-terraform-locks"
}

# Префикс тегов — видно в консоли AWS, к какому проекту относится ресурс
variable "project_tag" {
  type    = string
  default = "devops-lab"
}
