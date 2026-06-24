# Docker Buildx (multi-arch / arm64 builds)

> Build `linux/arm64` images locally (e.g. on an x86_64 laptop) for an Oracle Ampere A1 node, and push them to the in-cluster `docker-registry`.

Tooling: `scripts/buildx-bootstrap.sh` + `scripts/build-and-push.sh`

## Why

Oracle Cloud **Always Free** compute is **Ampere A1 (arm64)**. If you build on an
x86_64 machine, a plain `docker build` produces an amd64 image that will
`exec format error` / `CrashLoopBackOff` on the node. Buildx + QEMU lets you
cross-build arm64 images anywhere.

## One-time setup

```bash
./scripts/buildx-bootstrap.sh
```

This:
1. Registers QEMU binfmt handlers (`tonistiigi/binfmt --install arm64`) so the kernel can run arm64 binaries under emulation.
2. Creates a `docker-container` buildx builder named `forjate-arm64` and bootstraps it.

Verify the printed `Platforms:` line includes `linux/arm64`.

## Build & push an image

```bash
REGISTRY_HOST=registry.<IP>.sslip.io \
  ./scripts/build-and-push.sh <image> <context-dir> [tag]

# e.g.
REGISTRY_HOST=registry.1-2-3-4.sslip.io \
  ./scripts/build-and-push.sh minuta-api ../minuta-api latest
REGISTRY_HOST=registry.1-2-3-4.sslip.io \
  ./scripts/build-and-push.sh minuta-web ../minuta-web latest
```

Optional env:
- `REGISTRY_USER` + `REGISTRY_PASS` — `docker login` before pushing (if the registry is protected).
- `PLATFORM` — defaults to `linux/arm64`; set `linux/amd64,linux/arm64` for a multi-arch manifest.
- `BUILDX_BUILDER` — builder name (default `forjate-arm64`).

## Registry TLS

The `docker-registry` component is exposed at `registry.<IP>.sslip.io` with a
cert-manager Let's Encrypt cert (HTTP-01 works because `*.sslip.io` resolves to
your public IP). So `docker push` works over HTTPS **without** adding the host to
`insecure-registries`. If you start before TLS is issued, you can temporarily add
`{"insecure-registries":["registry.<IP>.sslip.io"]}` to the Docker daemon config.

## Notes

- Emulated arm64 builds are slower than native; for heavy build steps consider a
  native arm64 builder (a small Oracle A1 build node) registered with
  `docker buildx create --append`.
- Keep app `Dockerfile`s arch-agnostic (don't hardcode `FROM --platform=linux/amd64`);
  buildx injects `$TARGETPLATFORM`.
