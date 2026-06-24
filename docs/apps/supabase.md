# Supabase (self-hosted)

> Full self-hosted Supabase as a Forjate component: Postgres + Auth + REST + Realtime + Storage + Studio behind a Kong API gateway.

Component path: `k8s/components/apps/baas/supabase/`

## What it ships

| Sub-service | Image | Internal Service | Role |
|-------------|-------|------------------|------|
| `db/`       | `supabase/postgres` | `supabase-db:5432` | Postgres with Supabase roles/extensions + WAL logical replication |
| `auth/`     | `supabase/gotrue`   | `supabase-auth:9999` | JWT issuer / user management (GoTrue) |
| `rest/`     | `postgrest/postgrest` | `supabase-rest:3000` | Auto REST API over the DB |
| `realtime/` | `supabase/realtime` | `supabase-realtime:4000` | DB changes / broadcast over websockets |
| `storage/`  | `supabase/storage-api` + `imgproxy` | `supabase-storage:5000` | S3-like file storage (file backend on a PVC) + image transforms |
| `meta/`     | `supabase/postgres-meta` | `supabase-meta:8080` | DB introspection API (used by Studio) |
| `kong/`     | `kong:2.8.1` (db-less) | `supabase-kong:8000` | **Public API gateway** — single entrypoint routing `/auth /rest /realtime /storage` |
| `studio/`   | `supabase/studio`   | `supabase-studio:3000` | Admin UI |

Two ingresses are exposed: **`supabase-kong-ingress`** (the API — what your apps call) and **`supabase-studio-ingress`** (the admin UI).

## How the parts connect

- A single **`JWT_SECRET`** (in `supabase-secret`) signs and validates every token. The committed `ANON_KEY` / `SERVICE_ROLE_KEY` are the canonical Supabase **demo** keys, signed with the demo secret, so the stack boots out-of-the-box in a lab.
- All services connect to `supabase-db` with one shared password (`POSTGRES_PASSWORD`). On first boot `db/init-roles.sh` aligns every Supabase role (`authenticator`, `supabase_auth_admin`, `supabase_storage_admin`, …) to that password.
- Apps should talk **only to Kong** (`supabase-kong:8000` internally, or the Kong ingress host externally) — never directly to a sub-service. PostgREST is reached at `/rest/v1/`, GoTrue at `/auth/v1/`, Realtime at `/realtime/v1/`, Storage at `/storage/v1/`.

## Dependencies

Self-contained — ships its own Postgres (`supabase-db`). Do **not** also wire it to `components/apps/databases/postgres`; that's a separate, plain Postgres for other components.

## Using it in an overlay

```yaml
resources:
  - ../../components/apps/baas/supabase   # local, or ssh://...forjate//k8s/components/apps/baas/supabase?ref=v1.1.0
```

### The overlay MUST patch / override

1. **`supabase-secret`** — for anything beyond a throwaway lab:
   - new `JWT_SECRET` (≥ 32 chars),
   - **regenerated** `ANON_KEY` and `SERVICE_ROLE_KEY` signed with that secret (use `supabase` CLI or any JWT tool, `iss` = your project, `role` = `anon` / `service_role`),
   - strong `POSTGRES_PASSWORD`, `SECRET_KEY_BASE` (≥ 64 chars), `DB_ENC_KEY` (16 chars),
   - and the **matching keys inside `supabase-kong-config` `kong.yml`** (the `keyauth_credentials`) — they must equal `ANON_KEY` / `SERVICE_ROLE_KEY`.
2. **`supabase-config`** — real `SITE_URL` (your frontend), `API_EXTERNAL_URL` / `SUPABASE_PUBLIC_URL` (the Kong ingress host).
3. **`supabase-kong-ingress`** and **`supabase-studio-ingress`** — real hostnames.

Prefer `secretGenerator` + a `SealedSecret`/`external-secrets` flow for the secret values (see `docs/apps/sealed-secrets.md`).

## Notes / gotchas

- **arm64**: all `supabase/*`, `postgrest`, `kong`, and `darthsim/imgproxy` images are multi-arch — runs on Oracle Ampere A1.
- **Studio tag**: pinned to a known self-hosting tag; bump it together with the rest of the `supabase/*` images from the upstream self-hosting `docker-compose`.
- **Realtime** runs migrations + seed in its container `command` before starting; it needs `wal_level=logical` (set on `supabase-db`).
- **Storage + imgproxy** share one RWO PVC by living in the same pod (imgproxy as a sidecar) — avoids needing RWX storage.
- This is a **lab-grade starter**: single replica per service, file storage backend, shared superuser-ish password. For production, split role passwords, move Storage to S3/MinIO, and add backups on `supabase-db`.
