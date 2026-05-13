#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_FILE="${COMPOSE_FILE:-$ROOT_DIR/compose.yaml}"
ENV_FILE="${ENV_FILE:-$ROOT_DIR/.env}"

echo "== Dograh: Verify stack vs compose =="
echo "Compose: $COMPOSE_FILE"
echo "Env:     $ENV_FILE"
echo

if ! command -v docker >/dev/null 2>&1; then
  echo "ERROR: docker not found in PATH"
  exit 1
fi

if [ ! -f "$COMPOSE_FILE" ]; then
  echo "ERROR: compose.yaml not found at: $COMPOSE_FILE"
  exit 1
fi

if [ ! -f "$ENV_FILE" ]; then
  echo "WARN: .env not found at: $ENV_FILE (cloudflared token mode needs CLOUDFLARED_TOKEN)"
fi

cd "$ROOT_DIR"

echo "-- docker compose config (syntax check) --"
docker compose -f "$COMPOSE_FILE" config >/dev/null
echo "OK"
echo

echo "-- running services (compose) --"
docker compose -f "$COMPOSE_FILE" ps
echo

echo "-- verify MinIO ports meaning --"
echo "MinIO exposes:"
echo "  - S3/API:      :9000  (Dograh uses this internally via MINIO_ENDPOINT=minio:9000)"
echo "  - Web Console: :9001  (Browser UI)"
echo
echo "In Cloudflare Tunnel routes you typically point:"
echo "  - minio.<domain> -> http://minio:9001 (Console)"
echo "If you also want S3 API externally, add a *separate* hostname:"
echo "  - s3.<domain> -> http://minio:9000"
echo

echo "-- current container commands (live) --"
if docker inspect dograh-minio >/dev/null 2>&1; then
  echo "minio cmd:"
  docker inspect dograh-minio --format '{{json .Config.Cmd}}' | sed 's/^/  /'
else
  echo "minio container not found (dograh-minio)"
fi

if docker inspect dograh-cloudflared >/dev/null 2>&1; then
  echo "cloudflared args:"
  docker inspect dograh-cloudflared --format '{{json .Config.Cmd}}' | sed 's/^/  /'
else
  echo "cloudflared container not found (dograh-cloudflared)"
fi
echo

echo "-- desired cloudflared mode --"
echo "We want token-based tunnel mode so Cloudflare shows the tunnel as ACTIVE and serves your configured hostnames."
echo "This requires CLOUDFLARED_TOKEN in .env and a compose command like:"
echo "  tunnel --no-autoupdate run --token \${CLOUDFLARED_TOKEN}"
echo

if [ ! -f "$ENV_FILE" ] || ! grep -qE '^[[:space:]]*CLOUDFLARED_TOKEN=' "$ENV_FILE"; then
  echo "ERROR: CLOUDFLARED_TOKEN is missing in $ENV_FILE"
  echo "Add it, then re-run:"
  echo "  nano $ENV_FILE"
  echo "  CLOUDFLARED_TOKEN=...your token..."
  exit 2
fi

if docker inspect dograh-cloudflared >/dev/null 2>&1; then
  LIVE_CMD="$(docker inspect dograh-cloudflared --format '{{join .Config.Cmd " "}}')"
else
  LIVE_CMD=""
fi

if echo "$LIVE_CMD" | grep -qE '(^|[[:space:]])tunnel([[:space:]]|$).*(^|[[:space:]])run([[:space:]]|$).*--token'; then
  echo "OK: cloudflared is already running in token mode."
  exit 0
fi

echo "FIX: updating cloudflared command in compose.yaml + restarting cloudflared"

python3 - <<'PY'
import os, re, sys, time

compose_file = os.environ.get("COMPOSE_FILE")
if not compose_file:
  root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
  compose_file = os.path.join(root, "compose.yaml")

with open(compose_file, "r", encoding="utf-8") as f:
  text = f.read()

# Replace the cloudflared service command line inside the "cloudflared:" block.
# We only touch the first "command:" that appears under that service.
service_re = re.compile(r"(?ms)^  cloudflared:\n(?P<body>.*?)(?=^  [a-zA-Z0-9_-]+:|\Z)")
m = service_re.search(text)
if not m:
  print("ERROR: couldn't find 'cloudflared' service block in compose.yaml", file=sys.stderr)
  sys.exit(1)

body = m.group("body")
cmd_re = re.compile(r"(?m)^(?P<indent> {4})command:.*$")
cmd_m = cmd_re.search(body)
desired = "    command: tunnel --no-autoupdate run --token ${CLOUDFLARED_TOKEN}"

if cmd_m:
  body2 = body[:cmd_m.start()] + desired + "\n" + body[cmd_m.end():]
else:
  # Insert after image/container_name if no command exists.
  insert_at = 0
  lines = body.splitlines(True)
  for i, line in enumerate(lines):
    if line.strip().startswith("container_name:"):
      insert_at = i + 1
      break
    if line.strip().startswith("image:"):
      insert_at = i + 1
  lines.insert(insert_at, desired + "\n")
  body2 = "".join(lines)

new_text = text[:m.start("body")] + body2 + text[m.end("body"):]

if new_text == text:
  print("No change needed.")
  sys.exit(0)

backup = compose_file + ".bak." + time.strftime("%Y%m%d-%H%M%S")
with open(backup, "w", encoding="utf-8") as f:
  f.write(text)
with open(compose_file, "w", encoding="utf-8") as f:
  f.write(new_text)

print(f"Updated {compose_file}")
print(f"Backup  {backup}")
PY

docker compose -f "$COMPOSE_FILE" up -d --force-recreate cloudflared
echo
echo "-- cloudflared logs (tail) --"
docker compose -f "$COMPOSE_FILE" logs --tail=80 cloudflared
echo
echo "Done. Now check Cloudflare Dashboard -> Tunnel should become ACTIVE (Connector present)."

