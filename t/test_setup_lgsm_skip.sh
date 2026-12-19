#!/usr/bin/env bash
# setup_lgsm_user.sh must not re-download when the LGSM script already exists.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORKER="$ROOT/src/scripts/setup_lgsm_user.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

JOB_DIR="$TMP/job"
SERVER_DIR="$TMP/server"
mkdir -p "$JOB_DIR" "$SERVER_DIR"
printf '#!/bin/bash\nexit 0\n' > "$SERVER_DIR/ts3server"
chmod +x "$SERVER_DIR/ts3server"

UNIX_USER="$(id -un)"
bash "$WORKER" "$JOB_DIR" "$UNIX_USER" "$SERVER_DIR" ts3 ts3server

grep -qx ok "$JOB_DIR/status" || { echo "expected status ok"; cat "$JOB_DIR/status"; exit 1; }
grep -q "already present" "$JOB_DIR/output" || { echo "expected skip message"; cat "$JOB_DIR/output"; exit 1; }
[ ! -e "$SERVER_DIR/linuxgsm.sh" ] || { echo "must not download linuxgsm.sh"; exit 1; }
[ ! -e "$SERVER_DIR/ts3server-2" ] || { echo "must not create ts3server-2"; exit 1; }

echo "ok test_setup_lgsm_skip.sh"
