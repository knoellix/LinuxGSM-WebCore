#!/usr/bin/env bash
# ts3_ports.sh — keep the TeamSpeak virtual-server voice port aligned with
# ts3server.ini. After the first start TS3 stores the live port in
# ts3server.sqlitedb (servers.server_port); changing default_voice_port alone
# does not move the listener.

# Read default_voice_port from ts3server.ini. Prints the port or nothing.
ts3_ini_voice_port() {
    local server_dir="$1"
    local ini="$server_dir/serverfiles/ts3server.ini"
    local port=""
    [ -f "$ini" ] || return 0
    port="$(awk -F= '
        $1 == "default_voice_port" {
            gsub(/[[:space:]\r]/, "", $2)
            print $2
            exit
        }
    ' "$ini")"
    if [[ "$port" =~ ^[0-9]+$ ]] && (( port >= 1 && port <= 65535 )); then
        printf '%s\n' "$port"
    fi
}

# True when a ts3server process for this instance is running.
ts3_instance_running() {
    local server_dir="$1"
    pgrep -u "$(id -un)" -f "$server_dir/serverfiles/ts3server" >/dev/null 2>&1
}

# Copy ini default_voice_port into sqlite servers.server_port while stopped.
# Returns 0 when there is nothing to do or the update succeeded.
ts3_sync_voice_port() {
    local server_dir="$1"
    local db="$server_dir/serverfiles/ts3server.sqlitedb"
    local port current

    port="$(ts3_ini_voice_port "$server_dir")"
    [ -n "$port" ] || return 0
    [ -f "$db" ] || return 0

    if ts3_instance_running "$server_dir"; then
        echo "TS3: voice port sync skipped (server running)"
        return 0
    fi

    if ! command -v python3 >/dev/null 2>&1; then
        echo "ERROR: python3 is required to sync the TS3 voice port" >&2
        return 1
    fi

    current="$(python3 - "$db" "$port" <<'PY'
import sqlite3, sys
db, port = sys.argv[1], int(sys.argv[2])
con = sqlite3.connect(db)
try:
    row = con.execute("SELECT server_port FROM servers WHERE server_id=1").fetchone()
    current = int(row[0]) if row and row[0] is not None else 0
    if current != port:
        con.execute("UPDATE servers SET server_port=? WHERE server_id=1", (port,))
        con.commit()
        print(f"updated:{current}->{port}")
    else:
        print(f"unchanged:{port}")
finally:
    con.close()
PY
)" || {
        echo "ERROR: could not update TS3 sqlite voice port" >&2
        return 1
    }

    case "$current" in
        updated:*)
            echo "TS3: virtual server voice port ${current#updated:}"
            ;;
        unchanged:*)
            echo "TS3: virtual server voice port already ${current#unchanged:}"
            ;;
        *)
            echo "TS3: voice port sync result: $current"
            ;;
    esac
    return 0
}
