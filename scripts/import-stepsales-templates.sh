#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SQL_FILE="${SQL_FILE:-$ROOT_DIR/stepsales-templates/stepsales_templates.sql}"
COMPOSE_FILE="${COMPOSE_FILE:-$ROOT_DIR/compose.yaml}"

if ! command -v docker >/dev/null 2>&1; then
  echo "ERROR: docker not found in PATH"
  exit 1
fi

if [ ! -f "$SQL_FILE" ]; then
  echo "ERROR: SQL file not found: $SQL_FILE"
  exit 1
fi

if [ ! -f "$COMPOSE_FILE" ]; then
  echo "ERROR: compose file not found: $COMPOSE_FILE"
  exit 1
fi

cd "$ROOT_DIR"

echo "Importing Stepsales templates from:"
echo "  $SQL_FILE"
echo

docker compose -f "$COMPOSE_FILE" exec -T postgres sh -lc \
  'PGPASSWORD="${POSTGRES_PASSWORD:-postgres}" psql -U "${POSTGRES_USER:-postgres}" -d "${POSTGRES_DB:-postgres}"' \
  < "$SQL_FILE"

echo
echo "Done. You can now verify template counts in the UI or database."
