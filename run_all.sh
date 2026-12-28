#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

echo "==> 1. Запуск PostgreSQL и ClickHouse"
docker compose up -d --wait postgres clickhouse

echo "==> 2. Python-окружение"
uv sync --locked

echo "==> 3. Наполнение базы-источника"
uv run python generator/generate.py

echo "==> 4. Построение и тестирование хранилища (dbt)"
(cd dwh && DBT_PROFILES_DIR=. uv run --project .. dbt build)

echo "==> 5. OLAP-запросы"
uv run python olap/run.py
