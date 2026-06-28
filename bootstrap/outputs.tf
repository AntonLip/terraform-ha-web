# Имя бакета — подставьте в backend.hcl основного проекта
output "state_bucket_name" {
  value       = aws_s3_bucket.terraform_state.id
  description = "S3 bucket for Terraform remote state"
}

# Имя таблицы блокировок — поле dynamodb_table в backend.hcl
output "dynamodb_table_name" {
  value       = aws_dynamodb_table.terraform_locks.name
  description = "DynamoDB table for state locking"
}

output "aws_region" {
  value       = var.aws_region
  description = "Region where state resources live"
}

# Готовый фрагмент для backend.hcl — скопируйте после bootstrap apply
output "backend_hcl_snippet" {
  value = <<-EOT
    bucket         = "${aws_s3_bucket.terraform_state.id}"
    key            = "14.3/ha-web/terraform.tfstate"
    region         = "${var.aws_region}"
    dynamodb_table = "${aws_dynamodb_table.terraform_locks.name}"
    encrypt        = true
    profile        = "${var.aws_profile}"
  EOT
  description = "Paste into ../backend.hcl"
}
