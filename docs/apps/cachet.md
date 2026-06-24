# Cachet (status page)

> Open-source status page. Reusable Forjate component backed by the shared Postgres + Redis components.

Component path: `k8s/components/apps/status-page/cachet/`

## What it ships

| Resource | Purpose |
|----------|---------|
| `deployment.yaml` | Cachet app (`cachethq/docker:2.4`), port 8000 |
| `service.yaml` | `cachet:8000` |
| `ingress.yaml` | Traefik ingress, host patched per overlay |
| `configmap.yaml` (`cachet-config`) | non-secret env: `APP_URL`, DB/redis hosts, drivers, table prefix |
| `secret.yaml` (`cachet-secret`) | Laravel `APP_KEY` |

## Dependencies

Cachet does **not** ship its own database. The tenant overlay must also include:

```yaml
resources:
  - ../../components/apps/databases/postgres   # service: postgres:5432
  - ../../components/apps/databases/redis      # service: redis:6379
  - ../../components/apps/status-page/cachet
```

Cachet connects to the shared `postgres` service using the credentials in `postgres-secret`
(`POSTGRES_DB` / `POSTGRES_USER` / `POSTGRES_PASSWORD`) and namespaces its tables with the
`chq_` prefix, so it can coexist with other apps in the same database. Cache, sessions and the
queue go to the shared `redis` service.

## The overlay MUST patch

1. **`cachet-secret` `APP_KEY`** — a fresh key:
   ```bash
   docker run --rm cachethq/docker:2.4 php artisan key:generate --show
   # -> base64:....  put it in the overlay's secretGenerator
   ```
2. **`cachet-config` `APP_URL`** — the real public URL (e.g. `https://status.<IP>.sslip.io`).
3. **`cachet-ingress`** — the real hostname.

## Notes

- **arm64**: `cachethq/docker:2.4` is multi-arch — runs on Oracle Ampere A1.
- **First boot** runs DB migrations automatically; the `wait-for-db` init container holds until Postgres is reachable.
- **Setup wizard**: on first visit Cachet walks you through creating the admin user and the status page settings.
- **Persistence**: state lives in Postgres/Redis; the pod itself is stateless. To persist user-uploaded incident images, add a PVC mounted at the image upload path in a later iteration.
- For production, give Cachet its own database/role instead of sharing `mydb`, and put it behind the gotrue/oauth2-proxy auth chain if the status page should be private.
