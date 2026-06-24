# docker/.bashrc 設定詳解

コンテナ内で Bash を起動した際に読み込まれる設定ファイルです。

---

## 仕組み

compose.yml で読み取り専用のバインドマウントとしてコンテナに渡されます:

```yaml
volumes:
  - ./docker/.bashrc:/root/.bashrc:ro
```

| 設定 | 説明 |
|---|---|
| `/root/.bashrc` | root ユーザーの Bash 設定ファイルとしてマウント |
| `:ro` | 読み取り専用。コンテナ内から変更されない |

---

## 書式

通常の `.bashrc` と同じです。エイリアスや環境変数を記述できます。

```bash
# 例
alias be="bundle exec"
alias rs="bundle exec rspec"
```

---

## 現在の状態

空（コメントのみ）。必要に応じてエイリアス等を追加してください。
