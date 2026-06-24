# Rails ハンズオン 30分ショート版（受講者配布用）

## 今日やること
- scaffold で Post CRUD を作る
- 論理削除（deleted）を追加する
- 一覧で「削除済みも表示」を切り替える

## 0. 事前準備（講師側で完了済み想定）
- 参加者は README の「使い方 1〜4」を各自で実施済み
- 作業場所は Rails アプリのルートディレクトリ
- `docker compose ps` で `web` と `mysql` が起動している

## 1. まず動かす（6分）
プロジェクトルートで実行。

```bash
docker compose run --rm rails bin/rails g scaffold Post title:string body:text
docker compose run --rm rails bin/rails db:migrate
docker compose up -d
```

ブラウザで確認:
- http://localhost:3000/posts
- 一覧 / 新規作成 / 詳細 / 編集 / 削除

## 2. 論理削除を追加（10分）

### 2-1. migration 生成
```bash
docker compose run --rm rails bin/rails g migration AddDeletedToPosts deleted:boolean
```

生成された migration を修正:

```rb
add_column :posts, :deleted, :boolean, null: false, default: false
```

```bash
docker compose run --rm rails bin/rails db:migrate
```

### 2-2. Model 変更
app/models/post.rb

```rb
class Post < ApplicationRecord
  scope :active, -> { where(deleted: false) }
end
```

### 2-3. Controller 変更
app/controllers/posts_controller.rb

```rb
def index
  @include_deleted = params[:include_deleted] == "1"
  @posts = @include_deleted ? Post.order(created_at: :desc) : Post.active.order(created_at: :desc)
end

def destroy
  @post.update!(deleted: true)
  redirect_to posts_url, notice: "Post was successfully soft-deleted."
end
```

### 2-4. 一覧画面変更
app/views/posts/index.html.erb に追加:

```erb
<%= form_with url: posts_path, method: :get, local: true do %>
  <label>
    <%= check_box_tag :include_deleted, "1", @include_deleted %>
    削除済みも表示
  </label>
  <%= submit_tag "適用" %>
<% end %>
```

確認:
- 削除後、通常表示では見えない
- チェックを入れると見える

## 3. ふりかえり（5分）
- scaffold で土台はすぐ作れる
- 生成コードは普通に編集できる
- Rails は速く作れて、後から育てやすい

## 4. つまずいた時
```bash
docker compose ps
docker compose logs web --tail=100
docker compose run --rm rails bin/rails db:migrate:status
```
