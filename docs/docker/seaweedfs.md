# docker/seaweedfs 設定詳解

ローカル開発用の S3 互換オブジェクトストレージです。[SeaweedFS](https://github.com/seaweedfs/seaweedfs) を使用しています。

---

## サービス構成

### `seaweedfs`

```yaml
seaweedfs:
  image: chrislusf/seaweedfs:latest
  ports:
    - "9100:8333"
    - "9101:8888"
  command: "server -s3 -s3.config=/etc/seaweedfs/s3_config.json -s3.port=8333 -master.port=9333 -volume.port=8080 -volume.max=0 -dir=/data"
  volumes:
    - seaweedfs:/data
    - ./docker/seaweedfs/s3_config.json:/etc/seaweedfs/s3_config.json:ro
```

| 設定 | 説明 |
|---|---|
| `9100:8333` | S3 API エンドポイント。アプリからは `http://seaweedfs:8333` でアクセス |
| `9101:8888` | 管理 UI。ブラウザで `http://localhost:9101` からアクセス可能 |
| `-s3` | S3 互換 API を有効化 |
| `-s3.config` | 認証情報の設定ファイル |
| `-volume.max=0` | ボリュームサイズ制限なし |
| `seaweedfs:/data` | オブジェクトデータを名前付きボリュームに永続化 |

### `init-seaweedfs`

SeaweedFS 起動後に S3 バケットを自動作成するワンショットコンテナです。

```yaml
init-seaweedfs:
  image: amazon/aws-cli:latest
  depends_on:
    - seaweedfs
  environment:
    AWS_ACCESS_KEY_ID: seaweedfs
    AWS_SECRET_ACCESS_KEY: password
    AWS_DEFAULT_REGION: ap-northeast-1
```

| 設定 | 説明 |
|---|---|
| `depends_on: seaweedfs` | SeaweedFS コンテナの起動後に実行 |
| `until aws ... s3 ls` | S3 API が応答するまでポーリングで待機 |
| `s3 mb s3://バケット名 \|\| true` | バケットを作成。既に存在する場合はエラーを無視 |

作成されるバケット:

| バケット | 用途 |
|---|---|
| `user-image` | ユーザ画像 |

現在の `compose.yml` では `user-image` のみを作成します。複数バケットを使う場合は `entrypoint` に `aws ... s3 mb s3://バケット名 || true;` を追加してください。

---

## `s3_config.json`

SeaweedFS の認証設定ファイルです。

```json
{
  "identities": [
    {
      "name": "admin",
      "credentials": [{ "accessKey": "seaweedfs", "secretKey": "password" }],
      "actions": ["Admin", "Read", "List", "Tagging", "Write"]
    },
    {
      "name": "anonymous",
      "actions": ["Read"]
    }
  ]
}
```

| ID | アクセスキー | 権限 |
|---|---|---|
| `admin` | `seaweedfs` / `password` | 全権限 |
| `anonymous` | なし | 読み取りのみ |

---

## アプリからの接続

Rails アプリの `.env` で以下のように設定します:

```
AWS_ENDPOINT=http://seaweedfs:8333
AWS_ACCESS_KEY_ID=seaweedfs
AWS_SECRET_ACCESS_KEY=password
AWS_REGION=ap-northeast-1
```

---

## バケットの追加

`compose.yml` の `init-seaweedfs` の `entrypoint` に `aws ... s3 mb s3://新バケット名 || true;` を追記してください。
