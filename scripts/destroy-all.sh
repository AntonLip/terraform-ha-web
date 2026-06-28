#!/usr/bin/env bash
# Скрипт безопасного удаления стека: сначала снимает deletion protection, потом destroy

# set -e: выход при ошибке; -u: необъявленные переменные = ошибка; pipefail: ошибка в pipe не теряется
set -euo pipefail

# Переходим в корень проекта (родитель каталога scripts/)
cd "$(dirname "$0")/.."

# Профиль AWS — можно переопределить: AWS_PROFILE=other bash scripts/destroy-all.sh
export AWS_PROFILE="${AWS_PROFILE:-lab}"

# Инициализация с remote backend, если backend.hcl уже создан после bootstrap
if [[ -f backend.hcl ]]; then
  terraform init -backend-config=backend.hcl -reconfigure
else
  terraform init
fi

# Если включали alb_deletion_protection=true — ALB нельзя удалить; снимаем защиту
terraform apply -var='alb_deletion_protection=false' -auto-approve 2>/dev/null || true

# Удаляем всю инфраструктуру; "$@" — доп. аргументы (например -target=...)
terraform destroy -auto-approve "$@"
