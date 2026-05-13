# Dograh Stack (Compose)

This folder contains a Docker Compose stack for Dograh + dependencies.

## Start (first time)

```bash
docker compose -f compose.yaml up -d
```

If you want a stable project/stack name in OrbStack/Docker, set `COMPOSE_PROJECT_NAME`
in your `.env` (example in `.env.example`).

## SDK / Examples (outside containers)

This stack runs the Dograh platform in containers, but you can keep SDK + examples
on your host (outside containers).

So integrierst du sie (kurz):

1) Clone Repo:

```bash
git clone https://github.com/dograh-hq/dograh.git
```

2) Dein Stack läuft bereits:

```bash
cd "/Users/activi/Documents/New project 4"
docker compose up -d
```

3) SDK + Examples + Templates + KI-Agenten bleiben außerhalb der Container.

4) SDK installieren (editable):

```bash
cd dograh/sdk
pip install -e .
```

5) Examples ausführen (gegen `http://localhost:8000`):

```bash
cd dograh/examples
python deine_datei.py
```

Workflows werden per SDK oder UI erstellt/importiert. Kein Volume-Mount nötig.

## SDK / Examples (inside a container, optional)

If you prefer to keep the SDK + examples *inside* Docker, start the optional `sdk`
profile. This builds a small image that clones `dograh-hq/dograh` and installs
the SDK inside the container.

Start:

```bash
docker compose --profile sdk up -d --build
```

Run examples (inside the container) against the in-network API (`http://api:8000`):

```bash
docker compose exec sdk bash
# inside container:
cd /opt/dograh/examples
python deine_datei.py
```

Notes:
- This image clones from GitHub during build. If you want a pinned version, set
  `DOGRAH_REF` in `.env` (tag/branch/commit).
- The image includes `python-dotenv`, so the bundled Python examples can load their `.env`
  file without a manual `pip install`.
- The compose stack exports `DOGRAH_API_ENDPOINT`, `DOGRAH_API_URL`, and `DOGRAH_API_BASE`
  as `http://api:8000` for compatibility with both examples and SDK clients.

## Production notes (important)

- Change secrets in `.env` before exposing anything publicly:
  - `OSS_JWT_SECRET` (>= 32 chars)
  - `NEXTAUTH_SECRET` / `AUTH_SECRET` (>= 32 chars)
- This compose binds service ports to `127.0.0.1` by default (safer). If you need
  public access, put it behind a reverse proxy / firewall rules.
- For remote deployments, use the `remote` profile (nginx + coturn) once you have
  `nginx.conf`, `certs/`, and `turnserver.conf` set up.

### Where to set real secrets

Secrets live in `/Users/activi/Documents/New project 4/.env`.

Generate strong secrets on the host:

```bash
openssl rand -hex 32
```

Then paste them into `.env` for:
- `OSS_JWT_SECRET`
- `NEXTAUTH_SECRET` (and/or `AUTH_SECRET`)

### TLS (HTTPS) certificates

Put these files into `/Users/activi/Documents/New project 4/certs`:
- `fullchain.pem`
- `privkey.pem`

For local testing only, you can create a self-signed cert (browsers will warn):

```bash
openssl req -x509 -newkey rsa:2048 -keyout certs/privkey.pem -out certs/fullchain.pem -days 365 -nodes -subj "/CN=localhost"
```

### Remote profile (nginx + coturn)

Start with:

```bash
docker compose --profile remote up -d
```

Coturn config is in `/Users/activi/Documents/New project 4/turnserver.conf`. Update:
- `realm=...` (your domain)
- `static-auth-secret=...` (strong secret)
- `external-ip=...` if behind NAT

Verify:

```bash
docker compose ps
curl -I http://localhost:3010/
curl -I http://localhost:8000/docs
```

## “Auto-update” (digest-based, controlled)

This stack pins images by SHA256 digest for reproducibility. To update to the
latest upstream releases, run:

```bash
./scripts/update-and-restart.sh
```

That will:
1) pull the newest images behind the tracked tags (e.g. `:latest`, `:7`, `:pg17`)
2) rewrite `compose.yaml` with the new digests
3) restart the stack

## Useful checks

```bash
docker compose -f compose.yaml ps
docker compose -f compose.yaml logs -f api
```

Quick HTTP checks:

```bash
curl -i http://localhost:3010/
curl -i http://localhost:8000/api/v1/health
curl -i http://localhost:9000/minio/health/live
```

## Workflow templates

This stack includes a small, local template seed for the dashboard’s workflow template list.

Run once (idempotent):

```bash
docker compose --profile init run --rm seed-templates
```

Then open:
- Templates API: `http://localhost:8000/api/v1/workflow/templates`
- Inspector page: `http://localhost:3020`

### Use templates in the UI (current UI build)

In the current Dograh UI build, the templates are **not** shown as a separate list under
`Create Agent` (your dropdown only shows *Agent Builder* and *Blank Canvas*).

Templates are still present in the API, and you can use them in the UI by importing:

1) Export templates to JSON files:

```bash
python3 ./scripts/export-workflow-templates.py
```

This writes JSON files to:
- `/Users/activi/Documents/New project 4/exports/workflow-templates`

2) In the UI go to **Voice Agents** → **Upload Agent Definition** and upload one of the exported JSON files.

If you want “Create from template” directly inside the UI dropdown, we need to build a custom `dograh-ui`
image from source (UI change).

## Logs (optional)

For a persistent log UI (Loki + Grafana), start:

```bash
docker compose --profile observability up -d
```

Open Grafana: `http://localhost:3001` (default `admin` / `admin` unless overridden in `.env`).
