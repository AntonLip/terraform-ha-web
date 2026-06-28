# =============================================================================
# Lab 14.3 — HA web: ALB + ASG в публичных подсетях (официальные terraform-aws-modules)
# =============================================================================

# Провайдер AWS: region и profile из variables.tf
provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile

  # default_tags — FinOps + операционные теги на все ресурсы, создаваемые Terraform
  default_tags {
    tags = local.common_tags
  }
}

# Data source: список AZ в регионе, где state = "available" (не deprecated)
data "aws_availability_zones" "available" {
  state = "available"
}

# Data source: последний Amazon Linux 2023 AMI от AWS (owners = amazon)
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"] # wildcard подхватывает свежие патч-версии AMI
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# Локальные значения — вычисляем один раз, используем в модулях
locals {
  # Берём первые 2 AZ — достаточно для HA (ALB требует минимум 2 подсети)
  azs = slice(data.aws_availability_zones.available.names, 0, 2)

  # user-data для launch template: модуль autoscaling ждёт уже Base64 (см. variables.tf модуля)
  user_data = base64encode(file("${path.module}/user-data.sh"))
}

# -----------------------------------------------------------------------------
# Модуль VPC (terraform-aws-modules/vpc) — сеть без NAT Gateway (экономия в лабе)
# Документация: https://registry.terraform.io/modules/terraform-aws-modules/vpc/aws
# -----------------------------------------------------------------------------
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"

  name = "${var.name_prefix}-vpc"
  cidr = var.vpc_cidr

  azs            = local.azs
  public_subnets = var.public_subnet_cidrs

  # NAT не нужен: инстансы в public subnet выходят в интернет через IGW + public IP
  enable_nat_gateway = false
  single_nat_gateway = false

  # v5 модуля VPC: default = false — без этого dnf install в user-data не работает (нет маршрута в интернет)
  map_public_ip_on_launch = true

  # Имена подсетей в консоли AWS
  public_subnet_tags = {
    Name = "${var.name_prefix}-public"
  }

  tags = {
    Name = "${var.name_prefix}-vpc"
  }
}

# -----------------------------------------------------------------------------
# Security Group для ALB — принимает HTTP с интернета
# Модуль: terraform-aws-modules/security-group/aws
# -----------------------------------------------------------------------------
module "alb_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "~> 5.0"

  name        = "${var.name_prefix}-alb-sg"
  description = "Allow HTTP from internet to ALB"
  vpc_id      = module.vpc.vpc_id

  # ingress_with_cidr_blocks — правило «откуда» по CIDR (0.0.0.0/0 = весь интернет)
  ingress_with_cidr_blocks = [
    {
      from_port   = 80
      to_port     = 80
      protocol    = "tcp"
      cidr_blocks = "0.0.0.0/0"
      description = "HTTP from anywhere"
    }
  ]

  # Предопределённое правило «весь исходящий трафик»
  egress_rules = ["all-all"]
}

# -----------------------------------------------------------------------------
# Security Group для EC2 — принимает HTTP только от ALB (defense in depth)
# -----------------------------------------------------------------------------
module "app_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "~> 5.0"

  name        = "${var.name_prefix}-app-sg"
  description = "Allow HTTP from ALB to web instances"
  vpc_id      = module.vpc.vpc_id

  # ingress_with_source_security_group_id — трафик только от SG балансировщика
  ingress_with_source_security_group_id = [
    {
      from_port                = 80
      to_port                  = 80
      protocol                 = "tcp"
      source_security_group_id = module.alb_sg.security_group_id
      description              = "HTTP from ALB"
    }
  ]

  egress_rules = ["all-all"]
}

# -----------------------------------------------------------------------------
# Application Load Balancer + listener + target group
# Модуль: terraform-aws-modules/alb/aws
# -----------------------------------------------------------------------------
module "alb" {
  source  = "terraform-aws-modules/alb/aws"
  version = "~> 9.0"

  name               = "${var.name_prefix}-alb"
  load_balancer_type = "application" # L7 балансировщик для HTTP
  vpc_id             = module.vpc.vpc_id
  subnets            = module.vpc.public_subnets # ALB в public subnets (multi-AZ)

  security_groups = [module.alb_sg.security_group_id]

  # idle_timeout — сколько секунд держать idle-соединение (по умолчанию 60)
  idle_timeout = 60

  # false для лабы — иначе terraform destroy не сможет удалить ALB
  enable_deletion_protection = var.alb_deletion_protection

  # Listeners: порт 80 HTTP → forward на target group "web"
  listeners = {
    http = {
      port     = 80
      protocol = "HTTP"

      forward = {
        target_group_key = "web"
      }
    }
  }

  # Target group: куда ALB шлёт трафик; health check на /
  target_groups = {
    web = {
      name_prefix       = "web-"
      protocol          = "HTTP"
      port              = 80
      target_type       = "instance"
      create_attachment = false # ASG сам регистрирует инстансы через target_group_arns

      health_check = {
        path                = "/"
        healthy_threshold   = 2
        unhealthy_threshold = 3
        timeout             = 5
        interval            = 30
      }
    }
  }

  tags = {
    Name = "${var.name_prefix}-alb"
  }
}

# -----------------------------------------------------------------------------
# Auto Scaling Group + Launch Template
# Модуль: terraform-aws-modules/autoscaling/aws
# -----------------------------------------------------------------------------
module "autoscaling" {
  source  = "terraform-aws-modules/autoscaling/aws"
  version = "~> 8.0"

  name = "${var.name_prefix}-asg"

  instance_name = "${var.name_prefix}-web" # Name на EC2 при propagate_at_launch

  min_size         = var.asg_min
  max_size         = var.asg_max
  desired_capacity = var.asg_desired
  key_name         = var.key_name
  # EC2 распределяются по public subnets в разных AZ
  vpc_zone_identifier = module.vpc.public_subnets

  # ELB health check — ASG смотрит на health check ALB, а не только на статус EC2
  health_check_type         = "ELB"
  health_check_grace_period = 420 # секунд на boot + user-data (nginx быстрый, запас на dnf install)

  # Привязка ASG к target group ALB (v8+: traffic_source_attachments вместо target_group_arns)
  traffic_source_attachments = {
    web = {
      traffic_source_identifier = module.alb.target_groups["web"].arn
      traffic_source_type       = "elbv2" # Application/Network Load Balancer target group
    }
  }

  # Launch Template создаётся модулем автоматически
  launch_template_name    = "${var.name_prefix}-lt"
  launch_template_version = "$Latest" # всегда последняя версия LT при изменениях

  image_id      = data.aws_ami.al2023.id
  instance_type = var.instance_type

  security_groups = [module.app_sg.security_group_id]

  user_data = local.user_data

  # IMDSv2 required — защита от SSRF-атак через metadata service
  metadata_options = {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  # FinOps-теги на EC2 через launch template
  tag_specifications = [
    {
      resource_type = "instance"
      tags          = local.instance_tags
    }
  ]

  # FinOps-теги на ASG + propagate_at_launch → те же теги на каждый EC2
  tags = local.common_tags
}
