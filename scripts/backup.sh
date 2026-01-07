#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source /etc/restic/restic.env

"$SCRIPT_DIR/check-mount.sh"

exec restic backup "$HOME" \
  --exclude-file "$SCRIPT_DIR/../config/excludes.txt" \
  --one-file-system \
  --tag home,debian13,kvm,podman
