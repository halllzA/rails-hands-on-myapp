# 環境構築手順
1. 本リポジトリをclone、zipファイルダウンロードなりでローカルに資材を落とす
2. `.env`をルート直下に作成し、下記をコピペ

```.env
AWS_ENDPOINT=http://seaweedfs:8333
AWS_ACCESS_KEY_ID=seaweedfs
AWS_SECRET_ACCESS_KEY=password
AWS_REGION=ap-northeast-1

DB_HOST=mysql
DB_PASSWORD=password
```

3. 下記を実行
```zsh
make setup
```
