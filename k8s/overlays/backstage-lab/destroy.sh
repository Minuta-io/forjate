#!/usr/bin/env bash
# backstage-lab — tear down. Removes the overlay's resources. Pass --cluster to
# also delete the k3d cluster created by 01_init_cluster.sh.

set -euo pipefail
OVERLAY_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLUSTER_NAME="${CLUSTER_NAME:-backstage-lab}"

kubectl kustomize "$OVERLAY_DIR" | kubectl delete --ignore-not-found -f - || true
# Cluster-scoped RBAC isn't namespaced; remove it explicitly.
kubectl delete clusterrolebinding backstage-kubernetes-reader --ignore-not-found
kubectl delete clusterrole backstage-kubernetes-reader --ignore-not-found
kubectl delete namespace backstage-lab --ignore-not-found

if [[ "${1:-}" == "--cluster" ]]; then
  command -v k3d >/dev/null 2>&1 && k3d cluster delete "$CLUSTER_NAME" || true
fi
echo "Done."
