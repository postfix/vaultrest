#!/usr/bin/env bash
set -euo pipefail
source /etc/restic/restic.env

restic snapshots
echo
echo "Example restore:"
echo "restic restore <SNAPSHOT_ID> --target /tmp/restore"
