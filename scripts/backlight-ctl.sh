#!/usr/bin/env bash
# MARATHON Tactical — Hybrid-GPU Backlight Controller (internal panel over nvidia_0)

set -euo pipefail

ARG="${1:-}"
if [[ -z "$ARG" || ! "$ARG" =~ ^[0-9]{1,3}%[+-]?$ ]]; then
    echo "Usage: $0 <delta|percent> (e.g. 5%+ or 5%- or 50%)" >&2
    exit 2
fi

BRIGHTNESSCTL_BIN="${MARATHON_BACKLIGHT_BIN:-brightnessctl}"
if ! command -v "$BRIGHTNESSCTL_BIN" >/dev/null 2>&1; then
    echo "ERROR: brightnessctl not found in PATH" >&2
    exit 1
fi

pick_device() {
    local line dev class _cur _pct max lower score
    local best_dev="" best_score=-1 best_max=-1
    while IFS= read -r line; do
        [[ -n "$line" ]] || continue
        IFS=',' read -r dev class _cur _pct max <<< "$line"
        [[ "$class" == "backlight" && -n "$dev" ]] || continue
        lower="${dev,,}"
        max="${max//[^0-9]/}"
        max="${max:-0}"
        score=10
        case "$lower" in
            amdgpu_bl*|intel_backlight*|apple-panel-bl*|gmux_backlight*) score=100 ;;
            acpi_video*) score=40 ;;
            nvidia*) score=1 ;;
        esac
        if (( score > best_score || (score == best_score && max > best_max) )); then
            best_score="$score"
            best_max="$max"
            best_dev="$dev"
        fi
    done < <("$BRIGHTNESSCTL_BIN" -l -m -c backlight 2>/dev/null || true)
    printf '%s\n' "$best_dev"
}

DEV="$(pick_device)"
if [[ -n "$DEV" ]]; then
    "$BRIGHTNESSCTL_BIN" -d "$DEV" set "$ARG" >/dev/null
else
    "$BRIGHTNESSCTL_BIN" -c backlight set "$ARG" >/dev/null
fi

if command -v qs >/dev/null 2>&1; then
    qs ipc call marathon refreshBrightnessOsd >/dev/null 2>&1 || true
fi
