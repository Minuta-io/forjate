#!/usr/bin/env bash
# =============================================================================
# build-and-push.sh — Cross-build a linux/arm64 image and push to the registry
# Usage:
#   REGISTRY_HOST=registry.<IP>.sslip.io ./scripts/build-and-push.sh <image> <context-dir> [tag]
# Example:
#   REGISTRY_HOST=registry.1-2-3-4.sslip.io ./scripts/build-and-push.sh minuta-api ../minuta-api latest
# =============================================================================
# Requires ./scripts/buildx-bootstrap.sh to have run once (creates the builder).
# Optional env: REGISTRY_USER + REGISTRY_PASS to `docker login` first;
#               PLATFORM (default linux/arm64); BUILDX_BUILDER (default forjate-arm64).
# =============================================================================

set -euo pipefail

GREEN='\033[0;32m'; BLUE='\033[0;34m'; RED='\033[0;31m'; RESET='\033[0m'
log()  { echo -e "${GREEN}[✓]${RESET} $*"; }
info() { echo -e "${BLUE}[→]${RESET} $*"; }
error(){ echo -e "${RED}[✗]${RESET} $*" >&2; exit 1; }

IMAGE="${1:-}"; CONTEXT="${2:-}"; TAG="${3:-latest}"
[[ -z "$IMAGE" || -z "$CONTEXT" ]] && error "Usage: REGISTRY_HOST=... $0 <image> <context-dir> [tag]"
[[ -z "${REGISTRY_HOST:-}" ]] && error "REGISTRY_HOST not set (e.g. registry.1-2-3-4.sslip.io)"
[[ -d "$CONTEXT" ]] || error "Context dir not found: $CONTEXT"
[[ -f "$CONTEXT/Dockerfile" ]] || error "No Dockerfile in $CONTEXT"

PLATFORM="${PLATFORM:-linux/arm64}"
BUILDER_NAME="${BUILDX_BUILDER:-forjate-arm64}"
REF="${REGISTRY_HOST}/${IMAGE}:${TAG}"

# Optional registry login.
if [[ -n "${REGISTRY_USER:-}" && -n "${REGISTRY_PASS:-}" ]]; then
  info "Logging in to $REGISTRY_HOST as $REGISTRY_USER..."
  echo "$REGISTRY_PASS" | docker login "$REGISTRY_HOST" -u "$REGISTRY_USER" --password-stdin
fi

docker buildx inspect "$BUILDER_NAME" >/dev/null 2>&1 \
  || error "Builder '$BUILDER_NAME' missing — run ./scripts/buildx-bootstrap.sh first"

info "Building $REF for $PLATFORM ..."
docker buildx build \
  --builder "$BUILDER_NAME" \
  --platform "$PLATFORM" \
  --tag "$REF" \
  --push \
  "$CONTEXT"

log "Pushed $REF ($PLATFORM)"
