#!/bin/sh
set -e

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
ROOT="$(CDPATH= cd -- "$DIR/.." && pwd)"

docker exec -i dograh-postgres psql -U "${POSTGRES_USER:-postgres}" -d "${POSTGRES_DB:-postgres}" < "$ROOT/scripts/seed-workflow-templates.sql"
echo "Seeded workflow templates."

