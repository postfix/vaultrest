#!/usr/bin/env bash
set -euo pipefail
source /etc/restic/restic.env

restic forget \
  --keep-daily 7 \
  --keep-weekly 4 \
  --keep-monthly 6 \
  --prune
