# compose.yml 設定詳解

プロジェクトルートに配置された Docker Compose のサービス構成定義ファイルです。

---

## Extension Fields（拡張フィールド）

共通設定を DRY に管理するための仕組みです。`x-` プレフィックスの定義は YAML アンカーとして各サービスに埋め込まれます。

### `x-common`

`rails` / `web` サービスの共通設定です。各サービスは `<<: *common` で継承します。

```yaml
x-common: &common
  build:
    context: docker
    dockerfile: Dockerfile.dev
    args:
      RUBY_VERSION: '4.0.3'
      BUNDLER_VERSION: '4.0.9'
  image: rails-dev:1.0.0
  working_dir: /app
  stdin_open: true
  tty: true
  volumes:
    - .:/app:cached
    - bundle:/usr/local/bundle
    - rails_cache:/app/tmp/cache
    - history:/usr/local/hist
    - ./docker/.bashrc:/root/.bashrc:ro
  env_file: .env
  environment: &env
    RAILS_ENV: ${RAILS_ENV:-development}
    DATABASE_URL: mysql2://root:password@mysql:3306
    ...
  tmpfs:
    - /tmp
    - /app/tmp/pids
  depends_on:
    mysql:
      condition: service_healthy
```

#### ビルド設定

| 設定 | 説明 |
|---|---|
| `build.context: docker` | ビルドコンテキストは `docker/` ディレクトリ（Dockerfile.dev と Aptfile の配置場所） |
| `build.dockerfile: Dockerfile.dev` | 開発用 Dockerfile を明示指定（ルートの本番用 `Dockerfile` ではなく） |
| `build.args` | Dockerfile の `ARG` に渡すバージョン。**バージョンの一元管理場所** |
| `image: rails-dev:1.0.0` | イメージタグ。Dockerfile や args を変更したらバージョンを上げる |

#### 基本設定

| 設定 | 説明 |
|---|---|
| `working_dir: /app` | コンテナ内の作業ディレクトリ |
| `stdin_open: true` | 標準入力を開いたままにする（`docker run -i` 相当） |
| `tty: true` | TTY を割り当てる（`docker run -t` 相当）。`rails c` やデバッガに必要 |

#### tmpfs

| 設定 | 説明 |
|---|---|
| `tmpfs: /tmp` | 一時ファイルをメモリ上に配置（コンテナ停止時に自動消去） |
| `tmpfs: /app/tmp/pids` | `server.pid` がコンテナ異常終了後に残るのを防ぐ |

#### ボリューム

```yaml
volumes:
  - .:/app:cached
  - bundle:/usr/local/bundle
  - rails_cache:/app/tmp/cache
  - history:/usr/local/hist
  - ./docker/.bashrc:/root/.bashrc:ro
```

| マウント | 種類 | 説明 |
|---|---|---|
| `.:/app:cached` | バインドマウント | プロジェクトルートをコンテナの `/app` にマウント。`:cached` は macOS でのパフォーマンス向上 |
| `bundle:/usr/local/bundle` | 名前付きボリューム | gem データの永続化。イメージ再ビルドなしで `bundle install` が効く |
| `rails_cache:/app/tmp/cache` | 名前付きボリューム | Bootsnap / Rails キャッシュの永続化 |
| `history:/usr/local/hist` | 名前付きボリューム | bash / mysql / irb の履歴を永続化 |
| `./docker/.bashrc:/root/.bashrc:ro` | バインドマウント | コンテナ内の Bash 設定（読み取り専用） |

#### env_file

```yaml
env_file: .env
```

プロジェクトルートの `.env` ファイルを読み込みます。API キー等のシークレットはここに記述します。

#### 環境変数

| 変数 | 説明 |
|---|---|
| `RAILS_ENV` | ホストの `RAILS_ENV` があればその値を、なければ `development` を使用 |
| `DATABASE_URL` | MySQL への接続 URL。Rails（ActiveRecord）が標準サポート |
| `MALLOC_ARENA_MAX` | glibc のメモリアリーナ数を制限し、Ruby のメモリ使用量を抑制 |
| `WEB_CONCURRENCY` | Puma のワーカー数（デフォルト 1） |
| `BOOTSNAP_CACHE_DIR` | Bootsnap キャッシュの保存先（`/usr/local/bundle/_bootsnap`） |
| `XDG_DATA_HOME` | RuboCop 等のツールがキャッシュを保存する場所 |
| `HISTFILE` | Bash 履歴の保存先 |
| `MYSQL_HISTFILE` | MySQL クライアント履歴の保存先 |
| `IRB_HISTFILE` | IRB 履歴の保存先 |
| `EDITOR` | `rails credentials:edit` 等で使用するエディタ |

#### depends_on

```yaml
depends_on:
  mysql:
    condition: service_healthy
```

MySQL のヘルスチェックが通るまで、Ruby サービスの起動を待機させます。

---

## サービス

### `rails`

```yaml
rails:
  <<: *common
  command: bundle exec rails
  profiles:
    - tools
```

Rails コマンド実行用のサービスです。`rails c`、`db:migrate`、バッチタスク等に使います。`profiles: [tools]` のため、通常の `docker compose up` では自動起動せず、`docker compose run rails ...` の実行対象になります。

### `web`

```yaml
web:
  <<: *common
  command: bundle exec rails server -b 0.0.0.0
  ports:
    - '3000:3000'
  depends_on:
    mysql:
      condition: service_healthy
    init-seaweedfs:
      condition: service_completed_successfully
```

| 設定 | 説明 |
|---|---|
| `-b 0.0.0.0` | 全インターフェースでリッスン（コンテナ外からアクセス可能にする） |
| `ports: '3000:3000'` | ホストのポート 3000 をコンテナのポート 3000 にマッピング |
| `init-seaweedfs: service_completed_successfully` | S3 バケット作成が完了してから起動 |

### `mysql`

```yaml
mysql:
  image: mysql:8.4
  volumes:
    - mysql:/var/lib/mysql
  environment:
    TZ: Asia/Tokyo
    MYSQL_ROOT_PASSWORD: password
    MYSQL_ALLOW_EMPTY_PASSWORD: 'false'
  ports:
    - 3306
  healthcheck:
    test: mysqladmin ping -h 127.0.0.1 -u root -ppassword
    interval: 5s
    timeout: 5s
    retries: 10
```

| 設定 | 説明 |
|---|---|
| `mysql:/var/lib/mysql` | DB データを名前付きボリュームに永続化。`docker compose down` では消えない |
| `TZ: Asia/Tokyo` | タイムゾーンを日本時間に設定 |
| `MYSQL_ROOT_PASSWORD` | root ユーザーのパスワード |
| `ports: 3306` | コンテナのポートを公開（ホスト側はランダムポート） |
| `healthcheck` | `mysqladmin ping` で接続可能かを 5 秒間隔で確認。最大 10 回リトライ |

### `seaweedfs`

```yaml
seaweedfs:
  image: chrislusf/seaweedfs:latest
  ports:
    - "9100:8333"
    - "9101:8888"
  command: "server -s3 -s3.config=... -s3.port=8333 ..."
  volumes:
    - seaweedfs:/data
    - ./docker/seaweedfs/s3_config.json:/etc/seaweedfs/s3_config.json:ro
```

S3 互換のオブジェクトストレージです。詳細は [seaweedfs.md](./seaweedfs.md) を参照。

### `init-seaweedfs`

SeaweedFS 起動後に S3 バケットを自動作成するワンショットコンテナです。詳細は [seaweedfs.md](./seaweedfs.md) を参照。

---

## ボリューム

```yaml
volumes:
  bundle:
  history:
  rails_cache:
  mysql:
  seaweedfs:
```

| ボリューム | 用途 | リセット方法 |
|---|---|---|
| `bundle` | gem データ | `make reset` |
| `history` | bash / mysql / irb の履歴 | `make reset` |
| `rails_cache` | Bootsnap / Rails キャッシュ | `make reset` |
| `mysql` | DB データ | `make reset` |
| `seaweedfs` | S3 オブジェクトデータ | `make reset` |

すべて `make reset`（`docker compose down --volumes`）で一括削除されます。
