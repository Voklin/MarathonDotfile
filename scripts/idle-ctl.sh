#!/usr/bin/env bash
# MARATHON Tactical — Safe Hypridle Reload Helper (targets only user's hypridle daemon)

set -euo pipefail

XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
HYPRIDLE_CONF="${MARATHON_HYPRIDLE_CONF:-${XDG_CONFIG_HOME}/hypr/hypridle.conf}"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/marathon-tactical"
PID_FILE="${STATE_DIR}/hypridle.pid"

kill_pid_file() {
    local recorded
    if [[ -r "$PID_FILE" ]]; then
        recorded="$(tr -dc '0-9' <"$PID_FILE" 2>/dev/null || true)"
        if [[ -n "$recorded" && -r "/proc/${recorded}/cmdline" ]]; then
            local cmdline
            cmdline="$(tr '\0' ' ' <"/proc/${recorded}/cmdline" 2>/dev/null || true)"
            if [[ "$cmdline" == *"hypridle"* ]]; then
                kill -TERM "$recorded" 2>/dev/null || true
            fi
        fi
        rm -f -- "$PID_FILE"
    fi
}

kill_owned_hypridle() {
    kill_pid_file
    [[ -n "${WAYLAND_DISPLAY:-}" ]] || return 0

    local pid cmdline
    while IFS= read -r pid; do
        [[ -n "$pid" && "$pid" =~ ^[0-9]+$ ]] || continue
        [[ -r "/proc/${pid}/cmdline" ]] || continue
        cmdline="$(tr '\0' ' ' <"/proc/${pid}/cmdline" 2>/dev/null || true)"
        if [[ "$cmdline" == *"hypridle"* ]]; then
            kill -TERM "$pid" 2>/dev/null || true
        fi
    done < <(pgrep -u "$UID" -x hypridle 2>/dev/null || true)
}

cmd_reload() {
    if [[ ! -f "$HYPRIDLE_CONF" ]]; then
        echo "ERROR: Missing hypridle config: $HYPRIDLE_CONF" >&2
        exit 1
    fi
    if [[ "${MARATHON_IDLE_NO_SPAWN:-0}" == "1" ]]; then
        kill_pid_file
        printf 'IDLE_RELOAD_DRY_OK=%s\n' "$HYPRIDLE_CONF"
        return 0
    fi
    if [[ -z "${WAYLAND_DISPLAY:-}" ]]; then
        echo "WARNING: WAYLAND_DISPLAY unset; skipping hypridle restart" >&2
        return 0
    fi
    kill_owned_hypridle
    if ! command -v hypridle >/dev/null 2>&1; then
        echo "WARNING: hypridle binary not installed" >&2
        return 0
    fi
    mkdir -p -- "$STATE_DIR"
    nohup hypridle -c "$HYPRIDLE_CONF" >/dev/null 2>&1 </dev/null &
    local new_pid=$!
    printf '%s\n' "$new_pid" >"$PID_FILE"
    printf 'IDLE_RELOADED_PID=%s\n' "$new_pid"
}

if [[ $# -lt 1 || -z "${1:-}" ]]; then
    echo "Usage: idle-ctl.sh <reload|stop>" >&2
    exit 2
fi

case "$1" in
    reload) cmd_reload ;;
    stop) kill_owned_hypridle ;;
    *)
        echo "ERROR: Unsupported idle-ctl action: $1" >&2
        exit 2
        ;;
esac
