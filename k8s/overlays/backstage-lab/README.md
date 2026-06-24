# `backstage-lab`

The smallest way to **see Backstage working against infra running on your own
machine**. A local overlay (patrón LOCAL — no new repo), reached by
`kubectl port-forward`, with no Traefik / cert-manager / OAuth to configure.

Full Backstage design in [`docs/apps/backstage.md`](../../../docs/apps/backstage.md).

## What it deploys

Into the `backstage-lab` namespace:

| Workload | Why |
|----------|-----|
| `backstage` (+ `kubectl-proxy` sidecar) | the developer portal |
| `postgres` | Backstage's database |
| `whoami` | a tiny sample app, so the catalog has live infra to show |

Everything carries `app.kubernetes.io/overlay=backstage-lab` and its
`app.kubernetes.io/ait-component` label — which is exactly what Backstage's
Kubernetes plugin uses to map catalog entities to live pods.

## Prerequisites

1. **A local cluster** — `./01_init_cluster.sh` spins up a one-node k3d cluster.
   Already have kind / minikube / k3s? Point `KUBECONFIG` at it and skip step 1.
2. **A Backstage image.** Backstage has no generic image (plugins are compiled
   in). Build one once and set it in
   [`../../components/apps/developer-portal/backstage/deployment.yaml`](../../components/apps/developer-portal/backstage/deployment.yaml)
   (or patch `image:` from here):

   ```bash
   npx @backstage/create-app@latest
   # add: @backstage/plugin-kubernetes (+ -backend)
   #      @backstage/plugin-catalog-backend-module-github
   yarn workspace backend build:image -t ghcr.io/aitizate/backstage:latest
   k3d image import ghcr.io/aitizate/backstage:latest -c backstage-lab   # load into k3d
   ```
3. **(Optional) a GitHub token** in `secrets/backstage.env` (`GITHUB_TOKEN`).
   The factory repo is public, so catalog discovery works without one (just
   rate-limited); a private fork needs a PAT with `repo:read`.

## Run

```bash
./01_init_cluster.sh
export KUBECONFIG=~/.kube/backstage-lab.yaml
./02_deploy.sh
```

`02_deploy.sh` creates `secrets/*.env` from the templates on first run (with a
random `BACKEND_SECRET`), applies the overlay, waits for the pods, and prints
the port-forward command:

```bash
kubectl -n backstage-lab port-forward svc/backstage 7007:7007
# → http://localhost:7007  (click through the Guest sign-in)
```

## What you're validating

1. **Catalog** — discovered from the factory repo on GitHub: the `forjate`
   Domain, the overlay Systems, and component Resources/Components.
2. **Live Kubernetes view** — open the **`whoami`** (or `postgres`, `backstage`)
   entity → **Kubernetes** tab. You'll see the pod/deployment **running in your
   local cluster**, pulled live via the read-only ServiceAccount. That join —
   catalog entity ⇄ live workload — is the whole point.

> The overlay's own `backstage-lab` **System** entity only shows up after you
> push its `catalog-info.yaml` to `main`. The component entities (already on
> `main`) are enough to prove the live view locally.

## Tear down

```bash
./destroy.sh            # remove the overlay (keeps the cluster)
./destroy.sh --cluster  # also delete the k3d cluster
```

## Notes / scope

- **No `../../base`** on purpose: base brings Traefik, cert-manager (CRDs only —
  no controller), oauth2-proxy (needs a real secret) and the MinIO operator.
  None are needed to validate Backstage, and they'd make this not-small. The
  overlay drops Backstage's `Certificate` + `Ingress` (and whoami's) via
  `$patch: delete` so it applies on any bare cluster with zero CRDs.
- To graduate this toward production (real ingress + TLS), add `../../base`,
  restore the Ingress/Certificate, set a real hostname + ClusterIssuer, and
  swap guest auth for GitHub/Google — see the enable example in
  [`docs/apps/backstage.md`](../../../docs/apps/backstage.md).
