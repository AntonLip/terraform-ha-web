# =============================================================================
# FinOps — теги для учёта затрат (Cost Allocation Tags)
# =============================================================================
#
# Эти теги попадают на VPC, ALB, EC2, SG и др. через provider default_tags.
# На EC2-инстансы ASG — дополнительно через propagate_at_launch (module autoscaling).
#
# После apply активируйте теги в AWS Console:
#   Billing → Cost allocation tags → Activate (Environment, CostCenter, Owner, …)
#
# Документация: README.md → раздел «FinOps-теги»

locals {
  # FinOps-теги из terraform.tfvars + операционные (не для chargeback, но для поиска)
  common_tags = merge(
    var.finops_tags,
    {
      ManagedBy = "terraform" # кто управляет ресурсом (IaC)
      Lesson    = "14.3"      # номер урока — только для лабы
    }
  )

  # Теги для EC2-инстансов (launch template + ASG propagate_at_launch)
  instance_tags = merge(
    local.common_tags,
    {
      Name = "${var.name_prefix}-web"
    }
  )
}
