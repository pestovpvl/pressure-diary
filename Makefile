.DEFAULT_GOAL := help

COMPOSE ?= docker compose
WEB := $(COMPOSE) run --rm web
TEST_WEB := $(COMPOSE) run --rm -e RAILS_ENV=test web

.PHONY: help build dev down console shell db-prepare migrate test lint security audit logs check

help: ## Показать доступные команды
	@/usr/bin/printf '%s\n' \
	  'Pressure Diary — команды разработки' \
	  '' \
	  '  make build       Собрать Docker-образы' \
	  '  make dev         Запустить приложение и PostgreSQL' \
	  '  make down        Остановить контейнеры' \
	  '  make console     Открыть Rails console в web-контейнере' \
	  '  make shell       Открыть shell в web-контейнере' \
	  '  make db-prepare  Создать/обновить development-базу' \
	  '  make migrate     Выполнить миграции development-базы' \
	  '  make test        Подготовить test-базу и запустить тесты' \
	  '  make lint        Проверить стиль RuboCop' \
	  '  make security    Запустить Brakeman и bundler-audit' \
	  '  make audit       Проверить зависимости через bundler-audit' \
	  '  make logs        Следить за логами web, worker и db' \
	  '  make check       Запустить test, lint и security'

build: ## Собрать Docker-образы
	$(COMPOSE) build

dev: ## Запустить приложение и PostgreSQL
	$(COMPOSE) up

down: ## Остановить контейнеры
	$(COMPOSE) down

console: ## Открыть Rails console в web-контейнере
	$(WEB) ./bin/rails console

shell: ## Открыть shell в web-контейнере
	$(WEB) /bin/bash

db-prepare: ## Создать/обновить development-базу
	$(WEB) ./bin/rails db:prepare

migrate: ## Выполнить миграции development-базы
	$(WEB) ./bin/rails db:migrate

test: ## Подготовить test-базу и запустить тесты
	$(TEST_WEB) ./bin/rails db:prepare
	$(TEST_WEB) ./bin/rails test

lint: ## Проверить стиль RuboCop
	$(WEB) ./bin/rubocop

security: audit ## Запустить Brakeman и bundler-audit
	$(WEB) ./bin/brakeman --quiet

audit: ## Проверить зависимости через bundler-audit
	$(WEB) ./bin/bundler-audit check --update

logs: ## Следить за логами web, worker и db
	$(COMPOSE) logs --follow web worker db

check: test lint security ## Запустить все проверки
