#!/usr/bin/env bash
# backstage-lab — step 1 of 2: a tiny local k3d cluster.
#
# Idempotent: re-running on an existing cluster prints status and exits 0.
# Already have a local cluster (kind/minikube/k3s)? Skip this — just point
# KUBECONFIG at it and run ./02_deploy.sh.

set -euo pipefail

CLUSTER_NAME="${CLUSTER_NAME:-backstage-lab}"
K3D_IMAGE="${K3D_IMAGE:-rancher/k3s:v1.31.3-k3s1}"
KUBECONFIG_OUTPUT="${HOME}/.kube/${CLUSTER_NAME}.yaml"

GREEN='\033[0;32m'; BLUE='\033[0;34m'; YELLOW='\033[1;33m'; RESET='\033[0m'
log()  { echo -e "${GREEN}[✓]${RESET} $*"; }
info() { echo -e "${BLUE}[→]${RESET} $*"; }
warn() { echo -e "${YELLOW}[!]${RESET} $*"; }

missing=()
for cmd in k3d kubectl; do command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd"); done
if (( ${#missing[@]} > 0 )); then
  echo "Missing required commands: ${missing[*]}" >&2
  echo "  k3d:     https://k3d.io/#installation" >&2
  echo "  kubectl: https://kubernetes.io/docs/tasks/tools/" >&2
  exit 1
fi

if k3d cluster list "$CLUSTER_NAME" >/dev/null 2>&1; then
  warn "Cluster '${CLUSTER_NAME}' already exists. Skipping creation."
else
  info "Creating k3d cluster '${CLUSTER_NAME}' (single node)..."
  k3d cluster create "$CLUSTER_NAME" \
    --image "$K3D_IMAGE" \
    --k3s-arg "--disable=traefik@server:0" \
    --kubeconfig-update-default=false \
    --wait
  log "Cluster created"
fi

mkdir -p "$(dirname "$KUBECONFIG_OUTPUT")"
k3d kubeconfig get "$CLUSTER_NAME" > "$KUBECONFIG_OUTPUT"
log "Kubeconfig written to ${KUBECONFIG_OUTPUT}"

export KUBECONFIG="$KUBECONFIG_OUTPUT"
kubectl wait --for=condition=Ready node --all --timeout=120s >/dev/null
log "Node Ready"

echo ""
echo -e "${GREEN}Cluster ready.${RESET} Next:"
echo "  export KUBECONFIG=${KUBECONFIG_OUTPUT}"
echo "  ./02_deploy.sh"
