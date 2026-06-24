COMPOSE = docker compose

.DEFAULT_GOAL := help

.PHONY: setup
setup: ## 開発環境を一括セットアップ
	$(COMPOSE) build rails
	$(COMPOSE) up -d mysql seaweedfs init-seaweedfs
	$(COMPOSE) run --rm rails bundle install
	$(COMPOSE) run --rm rails bin/rails db:prepare
	$(COMPOSE) run --rm rails bin/rails db:migrate
	$(COMPOSE) run --rm rails bin/rails db:test:prepare
	$(COMPOSE) down
	$(COMPOSE) up -d

.PHONY: build
build: ## Docker イメージをビルド
	$(COMPOSE) build rails

.PHONY: reset
reset: ## ボリュームを全削除して再セットアップ
	$(COMPOSE) down --volumes
	$(MAKE) setup

.PHONY: help
help: ## このヘルプを表示
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-20s\033[0m %s\n", $$1, $$2}'
