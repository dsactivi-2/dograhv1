#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_FILE="${COMPOSE_FILE:-$ROOT_DIR/compose.yaml}"
ENV_FILE="${ENV_FILE:-$ROOT_DIR/.env}"
TMP_SERVICES_FILE="$(mktemp)"
trap 'rm -f "$TMP_SERVICES_FILE"' EXIT

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "ERROR: required command not found: $1"
    exit 1
  fi
}

echo "== Dograh Stack Fixes =="
echo "Root:    $ROOT_DIR"
echo "Compose: $COMPOSE_FILE"
echo "Env:     $ENV_FILE"
echo

require_command docker
require_command python3

if [ ! -f "$COMPOSE_FILE" ]; then
  echo "ERROR: compose file not found: $COMPOSE_FILE"
  exit 1
fi

python3 - "$COMPOSE_FILE" "$ENV_FILE" "$TMP_SERVICES_FILE" <<'PY'
import pathlib
import re
import sys
import time

compose_path = pathlib.Path(sys.argv[1])
env_path = pathlib.Path(sys.argv[2])
services_path = pathlib.Path(sys.argv[3])
text = compose_path.read_text(encoding="utf-8")
original = text

changed_services = []

def replace_service_block(service_name: str, updater):
    global text
    service_re = re.compile(
        rf"(?ms)^  {re.escape(service_name)}:\n(?P<body>.*?)(?=^  [a-zA-Z0-9_-]+:|\Z)"
    )
    match = service_re.search(text)
    if not match:
        return False
    body = match.group("body")
    new_body, changed = updater(body)
    if not changed:
        return False
    text = text[: match.start("body")] + new_body + text[match.end("body") :]
    changed_services.append(service_name)
    return True

def ensure_sdk_env(body: str):
    desired = {
        "DOGRAH_API_BASE": "${DOGRAH_API_BASE:-http://api:8000}",
        "DOGRAH_API_ENDPOINT": "${DOGRAH_API_ENDPOINT:-http://api:8000}",
        "DOGRAH_API_URL": "${DOGRAH_API_URL:-http://api:8000}",
    }
    env_re = re.compile(r"(?ms)^(?P<indent> {4})environment:\n(?P<env>(?: {6}.+\n)+)")
    match = env_re.search(body)
    if match:
      indent = match.group("indent")
      env_lines = match.group("env").splitlines()
      existing = {}
      for line in env_lines:
          stripped = line.strip()
          if ":" not in stripped:
              continue
          key, value = stripped.split(":", 1)
          existing[key.strip()] = value.strip()
      changed = False
      for key, value in desired.items():
          if existing.get(key) != value:
              existing[key] = value
              changed = True
      if not changed:
          return body, False
      ordered_keys = []
      for line in env_lines:
          stripped = line.strip()
          if ":" not in stripped:
              continue
          key = stripped.split(":", 1)[0].strip()
          if key not in ordered_keys:
              ordered_keys.append(key)
      for key in desired:
          if key not in ordered_keys:
              ordered_keys.append(key)
      new_env = "".join(f"{indent}  {key}: {existing[key]}\n" for key in ordered_keys)
      new_block = f"{indent}environment:\n{new_env}"
      body = body[: match.start()] + new_block + body[match.end() :]
      return body, True

    insert_after = re.search(r"(?m)^    depends_on:\n(?: {6}.+\n)+", body)
    new_env = "".join(f"      {key}: {value}\n" for key, value in desired.items())
    block = f"    environment:\n{new_env}"
    if insert_after:
        body = body[: insert_after.end()] + block + body[insert_after.end() :]
    else:
        body = block + body
    return body, True

def ensure_sdk_network(body: str):
    desired_network = "      - dograh-network"
    networks_re = re.compile(r"(?ms)^    networks:\n(?P<items>(?: {6}.+\n)+)")
    match = networks_re.search(body)
    if match:
        items = [line.rstrip() for line in match.group("items").splitlines()]
        if desired_network in items:
            return body, False
        items.append(desired_network)
        new_block = "    networks:\n" + "".join(f"{line}\n" for line in items)
        body = body[: match.start()] + new_block + body[match.end() :]
        return body, True

    insert_after = re.search(r"(?m)^    environment:\n(?: {6}.+\n)+", body)
    block = f"    networks:\n{desired_network}\n"
    if insert_after:
        body = body[: insert_after.end()] + block + body[insert_after.end() :]
    else:
        body += block
    return body, True

def ensure_cloudflared_command(body: str):
    if not env_path.exists():
        return body, False
    env_text = env_path.read_text(encoding="utf-8")
    if "CLOUDFLARED_TOKEN=" not in env_text:
        return body, False
    desired = "    command: tunnel --no-autoupdate --metrics 0.0.0.0:2000 run --token ${CLOUDFLARED_TOKEN}"
    cmd_re = re.compile(r"(?m)^    command:.*$")
    match = cmd_re.search(body)
    if match:
        if match.group(0) == desired:
            return body, False
        body = body[: match.start()] + desired + body[match.end() :]
        return body, True
    image_match = re.search(r"(?m)^    image:.*$\n", body)
    if image_match:
        body = body[: image_match.end()] + desired + "\n" + body[image_match.end() :]
    else:
        body = desired + "\n" + body
    return body, True

def ensure_api_command(body: str):
    desired = "    command: ./scripts/start_services_dev.sh"
    cmd_re = re.compile(r"(?m)^    command:.*$")
    match = cmd_re.search(body)
    if match:
        if match.group(0) == desired:
            return body, False
        body = body[: match.start()] + desired + body[match.end() :]
        return body, True
    image_match = re.search(r"(?m)^    container_name:.*$\n", body)
    if image_match:
        body = body[: image_match.end()] + desired + "\n" + body[image_match.end() :]
    else:
        body = desired + "\n" + body
    return body, True

replace_service_block("api", ensure_api_command)
replace_service_block("sdk", ensure_sdk_env)
replace_service_block("sdk", ensure_sdk_network)
replace_service_block("cloudflared", ensure_cloudflared_command)

if text != original:
    backup = compose_path.with_name(compose_path.name + ".bak." + time.strftime("%Y%m%d-%H%M%S"))
    backup.write_text(original, encoding="utf-8")
    compose_path.write_text(text, encoding="utf-8")
    print(f"UPDATED {compose_path}")
    print(f"BACKUP  {backup}")
else:
    print("NO_CHANGES")

services_path.write_text("\n".join(changed_services), encoding="utf-8")
PY

if ! docker compose -f "$COMPOSE_FILE" config >/dev/null; then
  echo "ERROR: docker compose config failed after patching"
  exit 1
fi

services_to_recreate=()
if grep -qx 'sdk' "$TMP_SERVICES_FILE" 2>/dev/null; then
  services_to_recreate+=(sdk)
fi
if grep -qx 'api' "$TMP_SERVICES_FILE" 2>/dev/null; then
  services_to_recreate+=(api)
fi
if grep -qx 'cloudflared' "$TMP_SERVICES_FILE" 2>/dev/null; then
  services_to_recreate+=(cloudflared)
fi

if [ "${#services_to_recreate[@]}" -gt 0 ]; then
  echo
  echo "Recreating services: ${services_to_recreate[*]}"
  docker compose -f "$COMPOSE_FILE" up -d --force-recreate "${services_to_recreate[@]}"
else
  echo
  echo "No known services require recreation."
fi

echo
echo "Running audit after fixes..."
"$ROOT_DIR/scripts/audit-stack.sh"
