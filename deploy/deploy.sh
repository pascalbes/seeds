#!/usr/bin/env bash
# Installs one SEEDS version on the production or the staging server.
# Run on the server by .github/workflows/production.yml (bash -s -- v2.0.23)
# and by .github/workflows/staging.yml (bash -s -- main-89fc850).
#
# - downloads the new version before touching the running one
# - only replaces the SEEDS container
# - goes back to the previous version if the new one does not become healthy
set -euo pipefail

IMAGE=ghcr.io/pascalbes/seeds
MIN_FREE_MB=3500

version="${1:-}"
# A release (v2.0.23) or a commit of main (main-89fc850)
if [[ ! "$version" =~ ^(v[0-9]+\.[0-9]+\.[0-9]+|main-[0-9a-f]{7})$ ]]; then
  echo "Expected a version such as v2.0.23 or main-89fc850, got '$version'" >&2
  exit 1
fi

cd /seeds
previous=$(sed -n 's/^SEEDS_VERSION=//p' .env)
if [[ -z "$previous" ]]; then
  echo "SEEDS_VERSION is missing from /seeds/.env" >&2
  exit 1
fi
echo "Deploying $version (currently $previous)"

free_mb=$(df --output=avail -BM / | tail -n 1 | tr -dc '0-9')
if ((free_mb < MIN_FREE_MB)); then
  echo "Only ${free_mb} MB free on the system disk, ${MIN_FREE_MB} MB needed. Nothing was changed." >&2
  exit 1
fi

# If this fails, the site keeps running on the previous version.
SEEDS_VERSION="$version" docker compose pull --quiet seeds </dev/null

start() {
  sed -i "s/^SEEDS_VERSION=.*/SEEDS_VERSION=$1/" .env
  docker compose up -d --no-deps --wait --wait-timeout 300 seeds </dev/null || return 1
  # nginx only looks up the SEEDS container address when it loads its configuration
  docker compose exec -T seeds_proxy nginx -s reload </dev/null || return 1
}

if ! start "$version"; then
  echo "$version did not start correctly. Its log is" >&2
  # Logs may contain user data: keep them on the server, not in the public GitHub log.
  docker compose logs --no-color --tail=200 seeds >"deploy-failure-$version.log" 2>&1 </dev/null || true
  chmod 600 "deploy-failure-$version.log"
  echo "saved on the server in /seeds/deploy-failure-$version.log" >&2
  echo "Going back to $previous" >&2
  start "$previous"
  exit 1
fi

# Keep the current and previous versions only, so that old ones do not fill the disk.
docker image ls "$IMAGE" --format '{{.Tag}}' | while read -r tag; do
  if [[ "$tag" != "$version" && "$tag" != "$previous" && "$tag" != "<none>" ]]; then
    docker image rm "$IMAGE:$tag" </dev/null || true
  fi
done

echo "$version is running"
