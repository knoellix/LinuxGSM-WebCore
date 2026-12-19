#!/usr/bin/env bash
# t/test_ts3_ports.sh — TS3 ini voice port is copied into sqlite while stopped.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../src/scripts/lib/ts3_ports.sh
. "$ROOT/src/scripts/lib/ts3_ports.sh"

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "OK: $*"; }

command -v python3 >/dev/null 2>&1 || { echo "SKIP: python3 missing"; exit 0; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/serverfiles"

cat > "$TMP/serverfiles/ts3server.ini" <<'EOF'
default_voice_port=9191
filetransfer_port=30033
EOF

python3 - "$TMP/serverfiles/ts3server.sqlitedb" <<'PY'
import sqlite3, sys
con = sqlite3.connect(sys.argv[1])
con.execute("CREATE TABLE servers (server_id INTEGER PRIMARY KEY, server_port INTEGER)")
con.execute("INSERT INTO servers (server_id, server_port) VALUES (1, 9987)")
con.commit()
con.close()
PY

port="$(ts3_ini_voice_port "$TMP")"
[ "$port" = "9191" ] || fail "ini voice port is '$port', expected 9191"
pass "reads default_voice_port from ts3server.ini"

ts3_sync_voice_port "$TMP" >/dev/null
got="$(python3 - "$TMP/serverfiles/ts3server.sqlitedb" <<'PY'
import sqlite3, sys
con = sqlite3.connect(sys.argv[1])
print(con.execute("SELECT server_port FROM servers WHERE server_id=1").fetchone()[0])
con.close()
PY
)"
[ "$got" = "9191" ] || fail "sqlite server_port is '$got', expected 9191"
pass "sync writes ini voice port into sqlite while stopped"

# Invalid / missing ini is a no-op.
rm -f "$TMP/serverfiles/ts3server.ini"
ts3_sync_voice_port "$TMP" >/dev/null
pass "missing ini is a no-op"

echo "All TS3 port sync checks passed"
