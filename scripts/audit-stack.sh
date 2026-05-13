#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_FILE="${COMPOSE_FILE:-$ROOT_DIR/compose.yaml}"
ENV_FILE="${ENV_FILE:-$ROOT_DIR/.env}"

PROJECT_SERVICES=(
  postgres
  redis
  minio
  api
  ui
  inspector
  sdk
  grafana
  loki
  promtail
  cloudflared
)

FAILURES=0
WARNINGS=0

section() {
  echo
  echo "== $1 =="
}

pass() {
  echo "PASS: $1"
}

warn() {
  echo "WARN: $1"
  WARNINGS=$((WARNINGS + 1))
}

fail() {
  echo "FAIL: $1"
  FAILURES=$((FAILURES + 1))
}

note() {
  echo "INFO: $1"
}

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "ERROR: required command not found: $1"
    exit 1
  fi
}

container_exists() {
  docker inspect "$1" >/dev/null 2>&1
}

container_running() {
  [ "$(docker inspect --format '{{.State.Running}}' "$1" 2>/dev/null || echo false)" = "true" ]
}

container_health() {
  docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$1" 2>/dev/null || echo "missing"
}

print_recent_logs() {
  local name="$1"
  if container_exists "$name"; then
    echo "-- recent logs: $name --"
    docker logs --tail 20 "$name" 2>&1 || true
  fi
}

check_container() {
  local service="$1"
  local container="dograh-$service"

  if ! container_exists "$container"; then
    warn "$container is not present"
    return
  fi

  if ! container_running "$container"; then
    fail "$container exists but is not running"
    print_recent_logs "$container"
    return
  fi

  local health
  health="$(container_health "$container")"
  case "$health" in
    healthy|none)
      pass "$container is running (health=$health)"
      ;;
    starting)
      warn "$container is still starting"
      ;;
    *)
      fail "$container is unhealthy (health=$health)"
      print_recent_logs "$container"
      ;;
  esac
}

docker_exec_py() {
  local container="$1"
  local script="$2"
  docker exec -i "$container" python - <<PY
$script
PY
}

section "Dograh Stack Audit"
echo "Root:    $ROOT_DIR"
echo "Compose: $COMPOSE_FILE"
echo "Env:     $ENV_FILE"

require_command docker
require_command python3

if [ ! -f "$COMPOSE_FILE" ]; then
  echo "ERROR: compose file not found: $COMPOSE_FILE"
  exit 1
fi

section "Compose Syntax"
if docker compose -f "$COMPOSE_FILE" config >/dev/null 2>&1; then
  pass "docker compose config is valid"
else
  fail "docker compose config failed"
fi

section "Containers"
for service in "${PROJECT_SERVICES[@]}"; do
  check_container "$service"
done

section "SDK Environment"
if container_running dograh-sdk; then
  sdk_env="$(docker exec dograh-sdk sh -lc 'env | grep "^DOGRAH_API" | sort' 2>/dev/null || true)"
  echo "${sdk_env:-INFO: no DOGRAH_API env vars found}"

  if echo "$sdk_env" | grep -q '^DOGRAH_API_BASE=http://api:8000$'; then
    pass "DOGRAH_API_BASE points to api container"
  else
    warn "DOGRAH_API_BASE is missing or not set to http://api:8000"
  fi

  if echo "$sdk_env" | grep -q '^DOGRAH_API_ENDPOINT=http://api:8000$'; then
    pass "DOGRAH_API_ENDPOINT points to api container"
  else
    fail "DOGRAH_API_ENDPOINT is missing in sdk container"
  fi

  if echo "$sdk_env" | grep -q '^DOGRAH_API_URL=http://api:8000$'; then
    pass "DOGRAH_API_URL points to api container"
  else
    fail "DOGRAH_API_URL is missing in sdk container"
  fi
else
  warn "Skipping sdk env checks because dograh-sdk is not running"
fi

section "API Reachability"
if container_running dograh-api; then
  api_cmd="$(docker inspect dograh-api --format '{{join .Config.Cmd " "}}' 2>/dev/null || true)"
  note "api command: ${api_cmd:-<none>}"
  if printf '%s\n' "$api_cmd" | grep -Fqx './scripts/start_services_dev.sh'; then
    pass "api command is pinned to start_services_dev.sh"
  else
    warn "api command is not pinned; image default may still bind uvicorn to localhost only"
  fi
else
  warn "Skipping api command check because dograh-api is not running"
fi

if container_running dograh-sdk; then
  sdk_probe="$(
    docker_exec_py dograh-sdk '
import httpx
urls = ["http://api:8000/docs", "http://api:8000/api/v1/health"]
for url in urls:
    try:
        response = httpx.get(url, timeout=5)
        print(f"{url} {response.status_code}")
    except Exception as exc:
        print(f"{url} ERROR {exc!r}")
' 2>/dev/null || true
  )"
  echo "$sdk_probe"
  if echo "$sdk_probe" | grep -q 'http://api:8000/api/v1/health 200'; then
    pass "sdk can reach api health endpoint"
  else
    fail "sdk cannot reach api health endpoint"
  fi
else
  warn "Skipping sdk -> api probe because dograh-sdk is not running"
fi

if container_running dograh-api; then
  api_probe="$(
    docker_exec_py dograh-api '
import socket
for host in ("127.0.0.1", "api"):
    sock = socket.socket()
    sock.settimeout(3)
    try:
        sock.connect((host, 8000))
        print(f"{host} OK")
    except Exception as exc:
        print(f"{host} FAIL {exc!r}")
    finally:
        sock.close()
' 2>/dev/null || true
  )"
  echo "$api_probe"
  if echo "$api_probe" | grep -q '^127.0.0.1 OK$'; then
    pass "api serves localhost:8000 inside container"
  else
    fail "api is not listening on 127.0.0.1:8000 inside container"
  fi
  if echo "$api_probe" | grep -q '^api OK$'; then
    pass "api resolves and accepts connections on api:8000 inside container"
  else
    warn "api:8000 from inside api container did not respond; localhost result is more important here"
  fi
else
  warn "Skipping in-container api socket probe because dograh-api is not running"
fi

section "Docker Networks"
sdk_networks="$(docker inspect dograh-sdk --format '{{range $name, $_ := .NetworkSettings.Networks}}{{$name}}{{"\n"}}{{end}}' 2>/dev/null || true)"
api_networks="$(docker inspect dograh-api --format '{{range $name, $_ := .NetworkSettings.Networks}}{{$name}}{{"\n"}}{{end}}' 2>/dev/null || true)"

echo "sdk networks:"
echo "${sdk_networks:-<none>}"
echo "api networks:"
echo "${api_networks:-<none>}"

if echo "$sdk_networks" | grep -qx 'dograhv1_dograh-network'; then
  pass "sdk is attached to dograh network"
else
  fail "sdk is not attached to dograhv1_dograh-network"
fi

if echo "$api_networks" | grep -qx 'dograhv1_dograh-network'; then
  pass "api is attached to dograh network"
else
  fail "api is not attached to dograhv1_dograh-network"
fi

section "HTTP Endpoints"
if container_running dograh-api; then
  api_http="$(
    docker_exec_py dograh-api '
import httpx
urls = ["http://127.0.0.1:8000/docs", "http://127.0.0.1:8000/api/v1/health"]
for url in urls:
    try:
        response = httpx.get(url, timeout=5)
        print(f"{url} {response.status_code}")
    except Exception as exc:
        print(f"{url} ERROR {exc!r}")
' 2>/dev/null || true
  )"
  echo "$api_http"
  if echo "$api_http" | grep -q 'http://127.0.0.1:8000/api/v1/health 200'; then
    pass "api health endpoint answers locally inside container"
  else
    fail "api health endpoint does not answer locally inside container"
  fi
fi

if container_running dograh-minio; then
  minio_health="$(container_health dograh-minio)"
  if [ "$minio_health" = "healthy" ]; then
    pass "minio healthcheck reports healthy"
  else
    fail "minio healthcheck is not healthy (health=$minio_health)"
  fi
fi

section "Cloudflared"
if container_exists dograh-cloudflared; then
  cf_cmd="$(docker inspect dograh-cloudflared --format '{{join .Config.Cmd " "}}' 2>/dev/null || true)"
  note "cloudflared command: ${cf_cmd:-<none>}"
  if echo "$cf_cmd" | grep -q -- '--token'; then
    pass "cloudflared uses token mode"
  else
    fail "cloudflared is not using token mode"
  fi
  if echo "$cf_cmd" | grep -q -- '--metrics'; then
    pass "cloudflared exposes metrics"
  else
    warn "cloudflared metrics flag is missing"
  fi
  print_recent_logs dograh-cloudflared
else
  warn "dograh-cloudflared is not present"
fi

section "Template Seed"
if container_running dograh-postgres; then
  template_count="$(
    docker exec dograh-postgres sh -lc \
      'PGPASSWORD="${POSTGRES_PASSWORD:-postgres}" psql -U "${POSTGRES_USER:-postgres}" -d "${POSTGRES_DB:-postgres}" -tAc "select count(*) from workflow_templates;"' \
      2>/dev/null || true
  )"
  template_count="$(echo "$template_count" | tr -d '[:space:]')"
  if [ -n "$template_count" ]; then
    note "workflow_templates rows: $template_count"
    if [ "$template_count" -gt 0 ] 2>/dev/null; then
      pass "template seed table contains data"
    else
      warn "workflow_templates table is empty"
    fi
  else
    warn "could not query workflow_templates count"
  fi
else
  warn "Skipping template count because dograh-postgres is not running"
fi

section "Summary"
echo "Failures: $FAILURES"
echo "Warnings: $WARNINGS"

if [ "$FAILURES" -gt 0 ]; then
  exit 1
fi

exit 0
