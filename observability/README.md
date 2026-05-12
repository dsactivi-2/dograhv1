# Observability (optional)

This optional profile adds:
- Loki (log storage)
- Promtail (collect Docker logs -> Loki)
- Grafana (log UI)

Start:

```bash
docker compose --profile observability up -d
```

Open:
- Grafana: http://localhost:3001 (default login: admin / admin)
- Loki: http://localhost:3100

Notes:
- Promtail reads Docker logs via the Docker socket. On OrbStack you may need to set
  `DOCKER_SOCK` in `.env` to `/Users/<you>/.orbstack/run/docker.sock`.
- In Grafana, use **Explore** to search/filter logs by labels like `compose_project`,
  `compose_service`, and `container`.
