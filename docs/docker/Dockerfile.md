# Dockerfile 設定詳解

本プロジェクトには2つの Dockerfile があります。

| ファイル | 用途 | 配置 |
|---|---|---|
| `Dockerfile` | 本番・ステージング用 | プロジェクトルート |
| `docker/Dockerfile.dev` | ローカル開発用 | `docker/` 配下 |

両方とも同じベースイメージ（`ruby:4.0.3-slim-bookworm`）を使用し、環境差異を最小化しています。

---

## 開発用: `docker/Dockerfile.dev`

compose.yml から参照される開発専用の Dockerfile です。

### ARG（ビルド引数）

```dockerfile
ARG RUBY_VERSION
ARG DISTRO_NAME=bookworm
ARG BUNDLER_VERSION
```

| 引数 | 説明 | デフォルト | 値の指定元 |
|---|---|---|---|
| `RUBY_VERSION` | Ruby のバージョン | なし（必須） | compose.yml の `args` |
| `DISTRO_NAME` | Debian リリース名 | `bookworm` | compose.yml の `args`（省略可） |
| `BUNDLER_VERSION` | Bundler のバージョン | なし（必須） | compose.yml の `args` |

### ベースイメージ

```dockerfile
FROM ruby:$RUBY_VERSION-slim-$DISTRO_NAME
```

`slim` を使うことでフルイメージ（約 1GB）に対して約 200MB に抑えています。本番と同じベースにすることで「開発では動くが本番で動かない」を防ぎます。

### apt パッケージのキャッシュ

```dockerfile
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
  --mount=type=cache,target=/var/lib/apt,sharing=locked \
  --mount=type=tmpfs,target=/var/log \
  ...
```

| 設定 | 説明 |
|---|---|
| `--mount=type=cache,target=/var/cache/apt` | apt のダウンロードキャッシュをビルド間で保持。再ビルド時にパッケージを再ダウンロードしない |
| `--mount=type=tmpfs,target=/var/log` | ログを一時領域に書き出し、イメージレイヤーに残さない |
| `rm -f /etc/apt/apt.conf.d/docker-clean` | Docker 公式イメージがキャッシュを自動削除する設定を無効化 |
| `DEBIAN_FRONTEND=noninteractive` | apt の対話プロンプトを抑制 |
| `--no-install-recommends` | 推奨パッケージをスキップしてイメージサイズを削減 |

### 共通依存パッケージ

| パッケージ | 用途 |
|---|---|
| `build-essential` | C 拡張を持つ gem のコンパイルに必要 |
| `gnupg2` | GPG 鍵の検証 |
| `curl` | ファイルのダウンロード |
| `less` | ページャ（ログ閲覧等） |
| `git` | gem の git ソース指定時に必要 |

### MySQL クライアント

| パッケージ | 用途 |
|---|---|
| `default-libmysqlclient-dev` | `mysql2` gem のビルドに必要な開発ヘッダ |
| `default-mysql-client` | `rails dbconsole` や直接の MySQL 接続に使用 |

### Aptfile によるパッケージインストール

```dockerfile
RUN --mount=type=bind,source=Aptfile,target=/tmp/Aptfile \
    apt-get install -yq --no-install-recommends \
      $(grep -Ev '^\s*#' /tmp/Aptfile | xargs)
```

`--mount=type=bind` でビルド時のみファイルを利用可能にします（`COPY` と違いレイヤーに残らない）。詳細は [Aptfile.md](./Aptfile.md) を参照。

### 環境変数

| 変数 | 値 | 説明 |
|---|---|---|
| `LANG` | `C.UTF-8` | デフォルトロケールを UTF-8 に設定 |
| `BUNDLE_JOBS` | `4` | gem の並列インストール数 |
| `BUNDLE_RETRY` | `3` | インストール失敗時のリトライ回数 |
| `BUNDLE_APP_CONFIG` | `.bundle` | Bundler 設定をプロジェクトルートの `.bundle/` に保存 |

### Bundler インストール

```dockerfile
ARG BUNDLER_VERSION
RUN gem update --system && \
    gem install bundler -v $BUNDLER_VERSION
```

バージョンは compose.yml の `args` で一元管理されています。

### 作業ディレクトリ

| 設定 | 説明 |
|---|---|
| `WORKDIR /app` | compose.yml のボリュームマウント先と一致させる |
| `EXPOSE 3000` | ドキュメント用（実際のポート公開は compose.yml で行う） |
| `CMD ["/bin/bash"]` | デフォルトコマンド。compose.yml の `command` で上書きされる |

---

## 本番用: `Dockerfile`

マルチステージビルドを採用しています。

### ビルドステージ（`build`）

gem のインストールと assets のコンパイルを行う作業用ステージです。

```dockerfile
FROM ruby:$RUBY_VERSION-slim-$DISTRO_NAME AS build
```

| 設定 | 説明 |
|---|---|
| `build-essential` | gem のコンパイルに必要（実行ステージには含めない） |
| `BUNDLE_WITHOUT=development:test` | 本番不要な gem を除外 |
| `BUNDLE_DEPLOYMENT=1` | Gemfile.lock に厳密に従う |
| `COPY Gemfile Gemfile.lock ./` → `bundle install` | gem をイメージに焼き込み |
| `COPY . .` → `rails assets:precompile` | アセットをプリコンパイル |

### 実行ステージ（最終イメージ）

ビルド済みの成果物だけをコピーした軽量な実行環境です。

```dockerfile
FROM ruby:$RUBY_VERSION-slim-$DISTRO_NAME
COPY --from=build --chown=rails:rails /app /app
COPY --from=build /usr/local/bundle /usr/local/bundle
```

| 設定 | 説明 |
|---|---|
| `default-libmysqlclient-dev` | mysql2 gem の実行時に必要 |
| `curl` | ヘルスチェック等に使用 |
| `useradd --create-home rails` → `USER rails` | 非 root ユーザーで実行（セキュリティ） |
| `RAILS_LOG_TO_STDOUT=1` | ログを標準出力に出力（コンテナ環境の標準） |
| `RAILS_SERVE_STATIC_FILES=1` | Rails が静的ファイルを配信 |

### 開発用との主な違い

| 観点 | 開発用 | 本番用 |
|---|---|---|
| ステージ | シングル | マルチ（build → 実行） |
| ソースコード | ボリュームマウント | `COPY` でイメージに含める |
| gem | ボリュームに保存 | イメージに焼き込み |
| build-essential | 残す | ビルドステージのみ（最終イメージに含めない） |
| 実行ユーザー | root | `rails`（非 root） |
| CMD | `/bin/bash` | `rails server` |
