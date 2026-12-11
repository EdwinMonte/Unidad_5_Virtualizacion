#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p backups
[[ -f .env ]] || { echo 'Falta .env.' >&2; exit 1; }
set -a; source .env; set +a
stamp="$(date +%F-%H%M%S)"
docker compose exec -T db pg_dump -U "$POSTGRES_USER" "$POSTGRES_DB" > "backups/db-$stamp.sql"
sha256sum "backups/db-$stamp.sql"
echo 'Copia backups/ fuera de esta VM.'

