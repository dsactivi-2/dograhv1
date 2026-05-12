#!/bin/sh
set -e

DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
ROOT="$(CDPATH= cd -- "$DIR/.." && pwd)"

python3 "$ROOT/scripts/update-compose-digests.py"
docker compose --project-directory "$ROOT" -f "$ROOT/compose.yaml" up -d
