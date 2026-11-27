#!/usr/bin/env bash
# MARATHON Tactical — Read-Only Hyprlock Perimeter Telemetry Helper

set -euo pipefail

cmd_battery() {
    local ps_root="${MARATHON_POWER_SUPPLY_DIR:-/sys/class/power_supply}"
    local bat cap status
    if [[ -d "$ps_root" ]]; then
        for bat in "$ps_root"/BAT*; do
            [[ -d "$bat" && -r "$bat/capacity" ]] || continue
            cap="$(tr -dc '0-9' <"$bat/capacity" 2>/dev/null || true)"
            status="UNKNOWN"
            if [[ -r "$bat/status" ]]; then
                status="$(tr '[:lower:]' '[:upper:]' <"$bat/status" | tr -d '\r\n')"
            fi
            [[ -n "$cap" ]] || cap="0"
            case "$status" in
                CHARGING) status="CHG" ;;
                DISCHARGING) status="BAT" ;;
                FULL) status="FULL" ;;
                "NOT CHARGING") status="HOLD" ;;
            esac
            printf 'PWR // %s%% [%s]\n' "$cap" "$status"
            return 0
        done
    fi
    printf 'PWR // AC ONLINE\n'
}

cmd_host() {
    local h
    h="$(uname -n 2>/dev/null || printf 'WORKSTATION')"
    h="${h^^}"
    if (( ${#h} > 18 )); then
        h="${h:0:15}..."
    fi
    printf 'HOST // %s\n' "$h"
}

if [[ $# -lt 1 || -z "${1:-}" ]]; then
    echo "Usage: lock-telemetry.sh <battery|host>" >&2
    exit 2
fi

case "$1" in
    battery) cmd_battery ;;
    host) cmd_host ;;
    *)
        echo "ERROR: Unsupported telemetry action: $1" >&2
        exit 2
        ;;
esac
