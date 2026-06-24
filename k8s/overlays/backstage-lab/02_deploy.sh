#!/usr/bin/env bash
# backstage-lab — step 2 of 2: deploy Backstage + Postgres + whoami, then port-forward.

set -euo pipefail

OVERLAY_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GREEN='\033[0;32m'; BLUE='\033[0;34m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; RESET='\033[0m'
log()  { echo -e "${GREEN}[✓]${RESET} $*"; }
info() { echo -e "${BLUE}[→]${RESET} $*"; }
warn() { echo -e "${YELLOW}[!]${RESET} $*"; }
err()  { echo -e "${RED}[✗]${RESET} $*" >&2; exit 1; }

command -v kubectl >/dev/null 2>&1 || err "kubectl not found."
kubectl cluster-info >/dev/null 2>&1 || err "kubectl can't reach a cluster — check KUBECONFIG (run ./01_init_cluster.sh)."

# ── Secrets: create from .example on first run ───────────────────────────────
rand() { openssl rand -base64 24 2>/dev/null || head -c 18 /dev/urandom | base64; }

if [ ! -f "$OVERLAY_DIR/secrets/postgres.env" ]; then
  cp "$OVERLAY_DIR/secrets/postgres.env.example" "$OVERLAY_DIR/secrets/postgres.env"
  log "Created secrets/postgres.env from template"
fi
if [ ! -f "$OVERLAY_DIR/secrets/backstage.env" ]; then
  sed "s|^BACKEND_SECRET=.*|BACKEND_SECRET=$(rand)|" \
    "$OVERLAY_DIR/secrets/backstage.env.example" > "$OVERLAY_DIR/secrets/backstage.env"
  log "Created secrets/backstage.env with a random BACKEND_SECRET"
fi
warn "Ensure POSTGRES_USER/PASSWORD match between backstage.env and postgres.env."

# ── Render once, reuse for the sanity check and the apply ────────────────────
MANIFEST="$(kubectl kustomize "$OVERLAY_DIR")"

# ── Sanity: is the image set to something real? ──────────────────────────────
if grep -q "image: ghcr.io/aitizate/backstage:latest" <<<"$MANIFEST"; then
  warn "Backstage image is still the placeholder ghcr.io/aitizate/backstage:latest."
  warn "Build your own (see README.md) and patch the image, or the pod won't start."
fi

info "Applying $OVERLAY_DIR ..."
kubectl apply -f - <<<"$MANIFEST"

info "Waiting for Postgres and Backstage to be ready..."
kubectl -n backstage-lab rollout status statefulset/postgres --timeout=180s || true
kubectl -n backstage-lab rollout status deploy/backstage --timeout=300s \
  || warn "Backstage didn't become Ready yet. Check: kubectl -n backstage-lab logs deploy/backstage -c backstage"

echo ""
log "Deployed. Open the UI with:"
echo "  kubectl -n backstage-lab port-forward svc/backstage 7007:7007"
echo "  → http://localhost:7007   (click 'Enter' on the Guest sign-in)"
echo ""
echo "Then: Catalog → open the 'whoami' or 'postgres' entity → Kubernetes tab."
echo "You should see the live pod running in THIS cluster."
