# Makefile 設定詳解

開発環境の構築・管理に使うコマンドの定義ファイルです。

---

## 共通変数

```makefile
COMPOSE = docker compose
```

| 設定 | 説明 |
|---|---|
| `docker compose` | ルートの compose.yml を自動検出 |

---

## コマンド

### `make setup`

```makefile
setup:
	$(COMPOSE) build rails
	$(COMPOSE) up -d mysql seaweedfs init-seaweedfs
	$(COMPOSE) run --rm rails bundle install
	$(COMPOSE) run --rm rails bin/rails db:prepare
	$(COMPOSE) run --rm rails bin/rails db:migrate
	$(COMPOSE) run --rm rails bin/rails db:test:prepare
	$(COMPOSE) down
	$(COMPOSE) up -d
```

開発環境の初回セットアップです。以下が順番に実行されます:

| ステップ | コマンド | 説明 |
|---|---|---|
| 1 | `build rails` | `rails` サービスのイメージをビルド |
| 2 | `up -d mysql seaweedfs init-seaweedfs` | MySQL、SeaweedFS、バケット初期化をバックグラウンドで起動 |
| 3 | `run --rm rails bundle install` | gem をインストール（`bundle` ボリュームに保存） |
| 4 | `run --rm rails bin/rails db:prepare` | DB が存在しなければ作成、存在すればマイグレーション実行 |
| 5 | `run --rm rails bin/rails db:migrate` | マイグレーションを明示実行 |
| 6 | `run --rm rails bin/rails db:test:prepare` | テスト用 DB の準備 |
| 7 | `down` → `up -d` | 一度クリーンに停止した後、全サービスを起動 |

`--rm` はコマンド実行後にコンテナを自動削除するオプションです。

---

### `make build`

```makefile
build:
	$(COMPOSE) build rails
```

`rails` サービスの Docker イメージを再ビルドします。以下を変更した場合に実行してください:

- `docker/Dockerfile.dev`
- `docker/Aptfile`
- `compose.yml` の `args`（`RUBY_VERSION`、`BUNDLER_VERSION`）

> ビルド後は compose.yml の `image` タグのバージョン番号も上げてください（例: `1.0.0` → `1.1.0`）。

---

### `make reset`

```makefile
reset:
	$(COMPOSE) down --volumes
	$(MAKE) setup
```

| ステップ | 説明 |
|---|---|
| `down --volumes` | 全コンテナを停止し、全ボリューム（DB データ、gem、キャッシュ、履歴、S3 データ）を削除 |
| `setup` | 上記の `make setup` を再実行 |

環境を完全にやり直したい場合に使います。

---

### `make help`

```makefile
help:
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
	  awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-20s\033[0m %s\n", $$1, $$2}'
```

各ターゲットの `##` コメントを抽出して一覧表示します。
