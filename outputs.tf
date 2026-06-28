# DNS-имя ALB — единая точка входа для curl/браузера
output "alb_dns_name" {
  value       = module.alb.dns_name
  description = "curl http://<this>/"
}

# ARN target group — нужен для отладки и привязки ASG к балансировщику
output "target_group_arn" {
  value       = module.alb.target_groups["web"].arn
  description = "Target group ARN attached to ASG"
}

# ID VPC — полезно для ручной диагностики в консоли AWS
output "vpc_id" {
  value       = module.vpc.vpc_id
  description = "VPC identifier"
}

# FinOps-теги, применённые ко всем ресурсам — для проверки и Cost Explorer
output "finops_tags" {
  value       = local.common_tags
  description = "Cost allocation tags applied via default_tags and ASG propagation"
}
