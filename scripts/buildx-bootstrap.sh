#!/usr/bin/env bash
# =============================================================================
# buildx-bootstrap.sh — Prepare local Docker Buildx for multi-arch (arm64) builds
# Usage: ./scripts/buildx-bootstrap.sh
# =============================================================================
# Sets up an emulated cross-compile toolchain so an x86_64 laptop can build
# linux/arm64 images for an Oracle Ampere A1 (or any arm64 node). Idempotent.
# =============================================================================

set -euo pipefail

GREEN='\033[0;32m'; BLUE='\033[0;34m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; RESET='\033[0m'
log()  { echo -e "${GREEN}[✓]${RESET} $*"; }
info() { echo -e "${BLUE}[→]${RESET} $*"; }
warn() { echo -e "${YELLOW}[!]${RESET} $*"; }
error(){ echo -e "${RED}[✗]${RESET} $*" >&2; exit 1; }

BUILDER_NAME="${BUILDX_BUILDER:-forjate-arm64}"

command -v docker >/dev/null || error "docker not found in PATH"
docker buildx version >/dev/null 2>&1 || error "docker buildx not available — install Docker >= 19.03 / buildx plugin"

# 1. Register QEMU/binfmt handlers so the kernel can run arm64 binaries.
info "Registering QEMU binfmt handlers (tonistiigi/binfmt)..."
docker run --privileged --rm tonistiigi/binfmt --install arm64 >/dev/null
log "binfmt: arm64 emulation registered"

# 2. Create (or reuse) a docker-container builder that supports multi-platform.
if docker buildx inspect "$BUILDER_NAME" >/dev/null 2>&1; then
  log "Builder '$BUILDER_NAME' already exists"
else
  info "Creating buildx builder '$BUILDER_NAME'..."
  docker buildx create --name "$BUILDER_NAME" --driver docker-container --use >/dev/null
  log "Builder created"
fi

docker buildx use "$BUILDER_NAME"
info "Bootstrapping builder (pulls buildkit image on first run)..."
docker buildx inspect --bootstrap "$BUILDER_NAME" | grep -E "Name:|Platforms:" || true

echo ""
log "Ready. Build arm64 images with:  ./scripts/build-and-push.sh <image> <context-dir>"
warn "Platforms line above must include linux/arm64."
