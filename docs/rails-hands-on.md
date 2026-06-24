# Rails ハンズオン手順（30分版 / Scaffold 先行）

## この進行の結論
30分なら、最初に scaffold で動く CRUD を作るのが最適です。  
その後で生成コードを読み、最後に論理削除を足して「Rails は速いだけでなく拡張しやすい」を体験してもらいます。

## ゴール
- 5分以内に「動く画面」を作る
- Model / Controller / View / Route / Migration の対応関係をつかむ
- 小さな要件変更（論理削除 + 絞り込み）を実装する

## タイムテーブル（30分）
1. 導入（2分）
2. scaffold で CRUD 生成（6分）
3. 生成コードを読む（7分）
4. 論理削除を追加（10分）
5. 振り返り（5分）

## 事前課題（参加者）
当日開始までに、README の「使い方 1〜4」を参加者自身で実施しておきます。

- Rails アプリ生成
- テンプレート一式コピー
- プロジェクト向け設定調整
- `make setup`

完了確認の目安:

- `docker compose ps` で `web` と `mysql` が起動している
- `http://localhost:3000` が表示できる

## 重要な前提
このリポジトリは Docker テンプレートなので、README の手順を省略すると `make setup` や scaffold 実行が失敗します。

## 0. 講師側の事前準備（開始前に完了しておく）
この章は当日の30分に含めません。

### 0-1. README 事前課題の完了確認
開始前に 2〜3 名をサンプル確認し、README の「使い方 1〜4」完了を確認します。

### 0-2. 当日の開始条件
全員が Rails アプリのルートディレクトリで作業できる状態にします。

## 1. 受講者が最初に実行するコマンド（6分）
題材は `Post` を使います。

```bash
docker compose run --rm rails bin/rails g scaffold Post title:string body:text
docker compose run --rm rails bin/rails db:migrate
docker compose up -d
```

ブラウザで `http://localhost:3000/posts` を開き、以下だけ確認します。
- 一覧表示
- 新規作成
- 詳細表示
- 編集
- 削除

## 2. 生成コードを読むポイント（7分）
コードは全部読まず、次の対応だけ押さえます。

1. Route: `resources :posts`
2. Controller: `index/show/new/create/edit/update/destroy`
3. Model: `Post < ApplicationRecord`
4. Migration: テーブル定義（title/body/timestamps）
5. View: `index/show/_form/new/edit`

講師トーク例:  
「今の1コマンドで、手で作ると時間がかかる MVC 一式が揃いました。これが CoC の強みです。」

## 3. 変更要求を1つ追加する（10分）
ここで「本番でありがちな追加要件」を実装します。

要件:
- 物理削除ではなく論理削除にする
- 一覧で「削除済みも表示」のオン/オフを切り替える

### 3-1. `deleted` カラム追加
```bash
docker compose run --rm rails bin/rails g migration AddDeletedToPosts deleted:boolean
```

生成された migration を次のように修正してから migrate します。

```rb
add_column :posts, :deleted, :boolean, null: false, default: false
```

```bash
docker compose run --rm rails bin/rails db:migrate
```

### 3-2. Model に scope 追加
`app/models/post.rb`

```rb
class Post < ApplicationRecord
  scope :active, -> { where(deleted: false) }
end
```

### 3-3. Controller の `index` と `destroy` を変更
`app/controllers/posts_controller.rb`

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

### 3-4. 一覧画面にチェック追加
`app/views/posts/index.html.erb` に以下を追加します。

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
- 削除操作後、通常表示では出ない
- チェックを入れると出る

## 4. まとめ（5分）
伝えることは次の3点だけで十分です。

1. scaffold で CRUD の土台は数分で作れる
2. 生成コードは普通の Rails コードなので、要件変更に合わせて編集できる
3. Rails の価値は「速く作る」だけでなく「後から育てやすい」こと

## 5. 講師用チェックリスト
- 受講者のブラウザで `http://localhost:3000/posts` が開ける
- `Post` が作成できる
- `destroy` 後に通常一覧では非表示
- 「削除済みも表示」で再表示できる

## 6. 補足（このリポジトリ運用）
- `rails` サービスは `profiles: [tools]` のため、Rails コマンドは `docker compose run --rm rails ...` を使う
- SeaweedFS の初期バケットは `user-image`
