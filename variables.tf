# Регион AWS, куда деплоим инфраструктуру (VPC, ALB, EC2)
variable "aws_region" {
  type    = string
  default = "us-west-1"
}

# Профиль из ~/.aws/credentials — НЕ регион! Смотрите секции [default], [lab] и т.д.
variable "aws_profile" {
  type    = string
  default = "default"
}

# Префикс имён ресурсов: devops-tf-14-3-alb, devops-tf-14-3-asg и т.д.
variable "name_prefix" {
  type    = string
  default = "devops-tf-14-3"
}

# CIDR всей VPC — частная сеть /16 даёт место для подсетей
variable "vpc_cidr" {
  type    = string
  default = "10.30.0.0/16"
}

# Публичные подсети по одной на AZ — ALB и EC2 будут в них (без NAT для экономии)
variable "public_subnet_cidrs" {
  type    = list(string)
  default = ["10.30.1.0/24", "10.30.2.0/24"]
}

# Тип инстанса ASG — t3.micro подходит для лабораторной нагрузки
variable "instance_type" {
  type    = string
  default = "t3.micro"
}

# Минимум инстансов в ASG — 1 означает, что хотя бы один сервер всегда работает
variable "asg_min" {
  type    = number
  default = 1
}

# Максимум инстансов — верхняя граница autoscaling
variable "asg_max" {
  type    = number
  default = 2
}

# Желаемое количество — стартовый размер группы (HA: 2 в разных AZ)
variable "asg_desired" {
  type    = number
  default = 2
}

# Защита ALB от случайного terraform destroy — для прода включайте true
variable "alb_deletion_protection" {
  type    = bool
  default = false
}

# Ключ для подключения к ec2
variable "key_name" {
  type    = string
  default = "devops-lab-key"
}

# -----------------------------------------------------------------------------
# FinOps — теги для Cost Explorer, Budgets и chargeback/showback
# Задаются в terraform.tfvars; попадают на все ресурсы через provider default_tags
# -----------------------------------------------------------------------------
variable "finops_tags" {
  description = "FinOps / cost allocation tags (активируйте в Billing → Cost allocation tags)"
  type = object({
    Environment = string # dev | staging | prod | lab — окружение для фильтрации затрат
    CostCenter  = string # GL-код или отдел, который оплачивает ресурс
    Owner       = string # команда или email ответственного (для алертов по бюджету)
    Project     = string # проект для группировки в Cost Explorer
    Application = string # имя сервиса/приложения (ALB+ASG в этой лабе)
  })

  default = {
    Environment = "lab"
    CostCenter  = "engineering"
    Owner       = "devops-team"
    Project     = "devops-lab"
    Application = "ha-web"
  }

  validation {
    condition     = contains(["dev", "staging", "prod", "lab"], var.finops_tags.Environment)
    error_message = "finops_tags.Environment must be one of: dev, staging, prod, lab."
  }
}
