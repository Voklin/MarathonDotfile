#!/usr/bin/env bash
# MARATHON Tactical — Safe Wayland Capture Helper (no sh -c; closes inherited Quickshell stdin pipe)

set -euo pipefail

if [[ $# -lt 1 || -z "${1:-}" ]]; then
    echo "Usage: capture-ctl.sh <region|picker> [args...]" >&2
    exit 2
fi

ACTION="$1"
shift

case "$ACTION" in
    region)
        BIN="${MARATHON_SLURP_BIN:-slurp}"
        ;;
    picker)
        BIN="${MARATHON_PICKER_BIN:-hyprpicker}"
        ;;
    *)
        echo "ERROR: Unsupported capture action: $ACTION" >&2
        exit 2
        ;;
esac

if ! command -v "$BIN" >/dev/null 2>&1; then
    echo "ERROR: Required capture binary not found: $BIN" >&2
    exit 127
fi

exec "$BIN" "$@" </dev/null
