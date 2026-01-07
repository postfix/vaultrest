#!/usr/bin/env bash
set -euo pipefail

MOUNTPOINT="/mnt/backup"

if ! mountpoint -q "$MOUNTPOINT"; then
  echo "❌ Backup disk not mounted: $MOUNTPOINT"
  exit 1
fi
