#!/usr/bin/env bash
# Replaces the staging data with a production backup.
# Run on the staging server by .github/workflows/staging-data.yml, after it
# copied the backup to /seeds/restore/<backup>: bash -s -- 2026-12-09T04:00:01
#
# Same steps as "Restore a backup" in deploy/README.md, so it also checks
# that the production backups can be restored.
set -euo pipefail

backup="${1:-}"
if [[ ! "$backup" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}$ ]]; then
  echo "Expected a backup name such as 2026-12-09T04:00:01, got '$backup'" >&2
  exit 1
fi

cd /seeds
if ! grep -q '^COMPOSE_FILE=.*docker-compose.staging.yml' .env; then
  echo "This is not the staging server: nothing was changed." >&2
  exit 1
fi

files="restore/$backup"
# Always remove the copy; after a failure, start SEEDS again whatever its data
trap 'status=$?; rm -rf "$files"; if ((status)); then docker compose up -d </dev/null || true; fi' EXIT
for file in db.mongodump spreadsheets.tar.gz; do
  if [[ ! -s "$files/$file" ]]; then
    echo "$files/$file is missing or empty: nothing was changed." >&2
    exit 1
  fi
done

version=$(sed -n 's/^SEEDS_VERSION=//p' .env)

docker compose stop seeds </dev/null

# Database. MongoDB's own accounts and settings (admin.system.*) are left untouched.
docker compose exec -T seeds_mongo sh -c \
  'mongorestore --quiet --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --archive --drop --nsInclude "admin.*" --nsExclude "admin.system.*"' \
  < "$files/db.mongodump"

# Spreadsheets. Extracted as root, in the SEEDS image, to keep the owner the
# application expects.
docker run --rm --user root --entrypoint sh -v /seeds:/seeds -w /seeds \
  "ghcr.io/pascalbes/seeds:$version" -c \
  "rm -rf spreadsheets.previous && if [ -d spreadsheets ]; then mv spreadsheets spreadsheets.previous; fi && tar -xzf '$files/spreadsheets.tar.gz' && rm -rf spreadsheets.previous" \
  </dev/null

# Database migrations of this version run when SEEDS starts
docker compose up -d --wait --wait-timeout 300 </dev/null
docker compose exec -T seeds_proxy nginx -s reload </dev/null

echo "Staging now runs $version on the production data of $backup"
