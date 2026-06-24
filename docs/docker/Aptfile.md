# docker/Aptfile 設定詳解

コンテナにインストールする追加 apt パッケージの一覧ファイルです。

---

## 書式

- 1行1パッケージで記述
- `#` でコメント
- 空行は無視される

```
# 例
vim          # rails credentials:edit 等でエディタが必要な場合
libvips-dev  # Active Storage の画像処理が必要な場合
```

---

## 仕組み

Dockerfile 内で以下のように読み込まれます:

```dockerfile
RUN --mount=type=bind,source=Aptfile,target=/tmp/Aptfile \
    apt-get install -yq --no-install-recommends \
      $(grep -Ev '^\s*#' /tmp/Aptfile | xargs)
```

| 設定 | 説明 |
|---|---|
| `--mount=type=bind` | ビルド時のみファイルを利用可能にする。`COPY` と違いイメージレイヤーに残らない |
| `grep -Ev '^\s*#'` | コメント行と空行を除外 |
| `xargs` | 残った行をスペース区切りで `apt-get install` に渡す |

---

## パッケージ追加時の手順

1. `docker/Aptfile` にパッケージ名を追記
2. `make build` でイメージを再ビルド
3. compose.yml の `image` タグのバージョンを上げる

---

## 現在の状態

以下のパッケージが定義されています。

- `libyaml-dev`
