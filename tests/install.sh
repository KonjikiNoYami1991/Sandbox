#!/usr/bin/env bash
# Runs the whole setup in a fresh container of the given image and checks the
# result. Usage: tests/install.sh <image>   (needs docker)
set -euo pipefail
cd "$(dirname "$0")/.."
IMAGE="${1:?usage: tests/install.sh <image>}"

PREPARE=":"   # minimal images may lack bash or curl
case "$IMAGE" in
  alpine:*)          PREPARE="apk add --no-cache bash curl" ;;
  debian:*|ubuntu:*) PREPARE="apt-get update -q && apt-get install -y -q curl ca-certificates" ;;
esac

docker run --rm -v "$PWD:/src:ro" "$IMAGE" sh -c "$PREPARE && exec bash /src/tests/install-inside.sh"
