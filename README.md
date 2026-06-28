# Lab 14.3 — terraform-ha-web

ALB + Target Group + Launch Template + ASG в публичных подсетях (без NAT).  
Используются официальные модули [terraform-aws-modules](https://github.com/terraform-aws-modules).

## 1. Bootstrap — S3 + DynamoDB для remote state

Сначала создайте бакет и таблицу блокировок (один раз на аккаунт/лабу):

```bash
cd bootstrap
cp terraform.tfvars.example terraform.tfvars
# Отредактируйте state_bucket_name — имя должно быть глобально уникальным

terraform init
terraform apply

# Скопируйте вывод backend_hcl_snippet в backend.hcl основного проекта:
terraform output -raw backend_hcl_snippet
cd ..
```

## 2. Основной стек — HA web

```bash
cp backend.hcl.example backend.hcl   # или вставьте snippet из bootstrap
cp terraform.tfvars.example terraform.tfvars

terraform init -backend-config=backend.hcl
terraform apply

curl -s "http://$(terraform output -raw alb_dns_name)/"
bash scripts/destroy-all.sh
```

## Модули AWS

| Компонент | Модуль |
|-----------|--------|
| VPC | `terraform-aws-modules/vpc/aws` |
| Security Groups | `terraform-aws-modules/security-group/aws` |
| ALB | `terraform-aws-modules/alb/aws` |
| ASG + Launch Template | `terraform-aws-modules/autoscaling/aws` |

## FinOps-теги

На все ресурсы навешиваются теги из `finops_tags` в `terraform.tfvars`:

| Тег | Назначение | Пример |
|-----|------------|--------|
| `Environment` | Окружение для фильтрации затрат | `lab`, `dev`, `prod` |
| `CostCenter` | Кто платит (отдел / GL-код) | `engineering` |
| `Owner` | Ответственная команда | `devops-team` |
| `Project` | Проект в Cost Explorer | `devops-lab` |
| `Application` | Имя сервиса | `ha-web` |

Дополнительно автоматически: `ManagedBy = terraform`, `Lesson = 14.3`.

### Настройка

```hcl
# terraform.tfvars
finops_tags = {
  Environment = "lab"
  CostCenter  = "engineering"
  Owner       = "anton@example.com"
  Project     = "devops-lab"
  Application = "ha-web"
}
```

После `terraform apply` проверьте теги:

```bash
terraform output finops_tags
```

### Активация в AWS (обязательно для биллинга)

Теги видны на ресурсах сразу, но **в Cost Explorer появляются только после активации**:

1. AWS Console → **Billing and Cost Management** → **Cost allocation tags**
2. Найдите `Environment`, `CostCenter`, `Owner`, `Project`, `Application`
3. Нажмите **Activate** для каждого (данные появятся через ~24 ч)

### Как пользоваться

**Cost Explorer** — группировка расходов:

1. Cost Explorer → **Cost allocation tags**
2. Filter: `Project = devops-lab`, `Application = ha-web`
3. Group by: `Service` (EC2, ELB, VPC…) или `Environment`

**Budgets** — алерт при превышении:

1. Budgets → Create budget → Cost budget
2. Filter by tag: `Project = devops-lab` + `Environment = lab`
3. Задайте лимит (например $10/мес) и email из `Owner`

**CLI — найти ресурсы лабы по тегам:**

```bash
aws resourcegroupstaggingapi get-resources \
  --tag-filters Key=Project,Values=devops-lab Key=Application,Values=ha-web \
  --region us-west-1
```

**CLI — затраты по тегу (после активации, Cost Explorer API):**

```bash
aws ce get-cost-and-usage \
  --time-period Start=2026-06-01,End=2026-06-30 \
  --granularity MONTHLY \
  --metrics BlendedCost \
  --filter '{"Tags":{"Key":"Project","Values":["devops-lab"]}}'
```

См. [14.3.1](../../14.3.1%20Terraform%20—%20отказоустойчивость%2C%20ALB%20и%20ASG%20в%20Terraform.md)
