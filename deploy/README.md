# Production deployment

Production runs on one server, in `/seeds`, with Docker Compose.

| File on the server | Content |
|---|---|
| `/seeds/docker-compose.yml` | Copy of [docker-compose.yml](./docker-compose.yml) |
| `/seeds/.env` | Secrets and deployed version, see [.env.example](./.env.example). Never commit it |
| `/seeds/nginx/nginx.conf` | Copy of [nginx/nginx.conf](./nginx/nginx.conf) |
| `/seeds/mongo`, `/seeds/spreadsheets` | Data |

A release does not update these files. When `docker-compose.yml` or `nginx.conf` changes here, copy it to the server by hand.

The staging server runs the same stack with the production data, and receives every commit of `main`: see [staging/README.md](./staging/README.md).

## Release a version

1. On GitHub: **Releases** > **Draft a new release**, create a tag such as `v2.0.23`, publish.
2. Wait for the build in **Actions** > **Production deployment**.
3. Click **Review deployments** and approve.

Only the SEEDS container is replaced. The new version is downloaded before the running one is stopped, and the previous version is put back if the new one does not become healthy.

The public page states the version it was built from, and the deployment fails if it is not the expected one. To check by hand, open the page source and look for `<meta name="version" content="v2.0.23" />`. The admin page has the same tag.

## Go back to an older version

**Actions** > **Production deployment** > **Run workflow**, enter the version (for example `v2.0.22`), then approve.

This does not undo database migrations. If the newer version changed the database, restore a backup as well.

## Restore a backup

Backups are stored on Swiss Backup, under `seeds:default/production/<date>`, for 30 days. The application data is in MongoDB's `admin` database.

**This replaces the current data.** On the server:

```bash
cd /seeds
backup=2026-12-09T17:30:01   # the backup to restore
mkdir -p "restore/$backup"
rclone copy --config /home/ubuntu/.config/rclone/rclone.conf "seeds:default/production/$backup" "restore/$backup"

docker compose stop seeds

# Database. MongoDB's own accounts and settings (admin.system.*) are left untouched.
docker compose exec -T seeds_mongo sh -c \
  'mongorestore --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --archive --drop --nsInclude "admin.*" --nsExclude "admin.system.*"' \
  < "restore/$backup/db.mongodump"

# Spreadsheets. The current ones are kept aside until you have checked the result.
mv spreadsheets "spreadsheets.before-restore"
tar -xzf "restore/$backup/spreadsheets.tar.gz"

docker compose up -d
docker compose exec -T seeds_proxy nginx -s reload
```

## Upgrade MongoDB, OnlyOffice, Redis or nginx

They are pinned in `docker-compose.yml` so that a release never upgrades them by surprise. Upgrade one at a time, after a backup and after checking free space with `df -h /`. MongoDB cannot be downgraded once its data has been upgraded.
