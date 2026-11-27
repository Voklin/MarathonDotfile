#!/usr/bin/env bash
# MARATHON Tactical — Local Wallpaper Scanner & Native File Picker Helper

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
MAX_FILES="${MARATHON_WALLPAPER_MAX:-180}"

emit_candidate_dirs() {
    if [[ -n "${MARATHON_WALLPAPER_DIRS:-}" ]]; then
        local IFS=':'
        local raw=()
        read -r -a raw <<<"${MARATHON_WALLPAPER_DIRS}"
        for d in "${raw[@]}"; do
            [[ -n "$d" ]] && printf '%s\n' "$d"
        done
        return 0
    fi

    local xdg_pics=""
    if command -v xdg-user-dir >/dev/null 2>&1; then
        xdg_pics="$(xdg-user-dir PICTURES 2>/dev/null || true)"
    fi

    local candidates=()
    if [[ -n "$xdg_pics" ]]; then
        candidates+=("$xdg_pics/Wallpapers" "$xdg_pics/wallpapers")
    fi
    candidates+=(
        "$HOME/Pictures/Wallpapers"
        "$HOME/Pictures/wallpapers"
        "$HOME/Изображения/Wallpapers"
        "$HOME/Изображения/wallpapers"
        "$HOME/Wallpapers"
        "$HOME/wallpapers"
        "$REPO_ROOT/design/wallpapers"
    )

    for d in "${candidates[@]}"; do
        [[ -n "$d" ]] && printf '%s\n' "$d"
    done
}

cmd_scan() {
    local -A seen_dirs=()
    local -A seen_files=()
    local -a scan_dirs=()
    local d canon

    while IFS= read -r d; do
        [[ -d "$d" ]] || continue
        canon="$(readlink -f -- "$d" 2>/dev/null || printf '%s' "$d")"
        if [[ -z "${seen_dirs[$canon]:-}" ]]; then
            seen_dirs[$canon]=1
            scan_dirs+=("$canon")
            printf 'DIR\t%s\n' "$canon"
        fi
    done < <(emit_candidate_dirs)

    local count=0
    local f fcanon fname folder clean_name clean_path clean_folder
    for d in "${scan_dirs[@]}"; do
        while IFS= read -r -d '' f; do
            fcanon="$(readlink -f -- "$f" 2>/dev/null || printf '%s' "$f")"
            [[ -f "$fcanon" ]] || continue
            if [[ -n "${seen_files[$fcanon]:-}" ]]; then
                continue
            fi
            seen_files[$fcanon]=1
            fname="${fcanon##*/}"
            folder="${fcanon%/*}"
            folder="${folder##*/}"
            clean_name="${fname//[$'\t\r\n']/ }"
            clean_path="${fcanon//[$'\t\r\n']/ }"
            clean_folder="${folder//[$'\t\r\n']/ }"
            printf 'FILE\t%s\t%s\t%s\n' "$clean_name" "$clean_path" "$clean_folder"
            count=$((count + 1))
            if (( count >= MAX_FILES )); then
                return 0
            fi
        done < <(
            find "$d" -maxdepth 4 -type f \
                \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.bmp' -o -iname '*.svg' \) \
                -print0 2>/dev/null | LC_ALL=C sort -z
        )
    done
}

default_start_dir() {
    local hint="${1:-}"
    if [[ -n "$hint" ]]; then
        if [[ -f "$hint" ]]; then
            dirname -- "$hint"
            return 0
        elif [[ -d "$hint" ]]; then
            printf '%s\n' "$hint"
            return 0
        fi
    fi
    local d
    while IFS= read -r d; do
        if [[ -d "$d" ]]; then
            printf '%s\n' "$d"
            return 0
        fi
    done < <(emit_candidate_dirs)
    printf '%s\n' "${HOME:-/}"
}

cmd_pick() {
    local start_dir
    start_dir="$(default_start_dir "${1:-}")"
    local selected=""
    local rc=0

    if [[ -n "${MARATHON_KDIALOG_BIN:-}" ]] || command -v kdialog >/dev/null 2>&1; then
        local bin="${MARATHON_KDIALOG_BIN:-kdialog}"
        selected="$("$bin" --title "MARATHON // SELECT WALLPAPER" --getopenfilename "$start_dir" "Images (*.png *.jpg *.jpeg *.webp *.bmp *.svg)" </dev/null)" || rc=$?
    elif [[ -n "${MARATHON_ZENITY_BIN:-}" ]] || command -v zenity >/dev/null 2>&1; then
        local bin="${MARATHON_ZENITY_BIN:-zenity}"
        selected="$("$bin" --file-selection --title="MARATHON // SELECT WALLPAPER" --filename="$start_dir/" --file-filter="Images | *.png *.jpg *.jpeg *.webp *.bmp *.svg" </dev/null)" || rc=$?
    else
        echo "ERROR: Neither kdialog nor zenity is installed" >&2
        exit 127
    fi

    if [[ "$rc" -ne 0 || -z "$selected" ]]; then
        exit 1
    fi
    if [[ ! -f "$selected" ]]; then
        echo "ERROR: Selected file does not exist: $selected" >&2
        exit 2
    fi
    readlink -f -- "$selected" 2>/dev/null || printf '%s\n' "$selected"
}

if [[ $# -lt 1 || -z "${1:-}" ]]; then
    echo "Usage: wallpaper-ctl.sh <scan|pick> [start_path]" >&2
    exit 2
fi

ACTION="$1"
shift

case "$ACTION" in
    scan)
        cmd_scan
        ;;
    pick)
        cmd_pick "${1:-}"
        ;;
    *)
        echo "ERROR: Unsupported wallpaper-ctl action: $ACTION" >&2
        exit 2
        ;;
esac
