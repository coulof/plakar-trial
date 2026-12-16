#!/bin/sh
# Build with podman or docker. Pushing is a separate step, see README.md.
set -eu
cd "$(dirname "$0")"
ENGINE=${ENGINE:-podman}
IMAGE=${IMAGE:-ghcr.io/coulof/plakar-k8s}
TAG=${TAG:-1.1.8}
exec "$ENGINE" build --platform linux/amd64 -t "$IMAGE:$TAG" -f Containerfile .
