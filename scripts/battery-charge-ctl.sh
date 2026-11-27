#!/usr/bin/env bash
# MARATHON Tactical — Battery Charging Mode Control (sysfs / Lenovo charge_types / ACPI)
# Supports: fast (Fast), normal (Standard), conservation (Long_Life / conservation_mode)

set -euo pipefail

POWER_SUPPLY_DIR="${MARATHON_POWER_SUPPLY_DIR:-/sys/class/power_supply}"
IDEAPAD_DIR="${MARATHON_IDEAPAD_DIR:-/sys/bus/platform/drivers/ideapad_acpi}"
PKEXEC_BIN="${MARATHON_PKEXEC:-pkexec}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SELF_PATH="${SCRIPT_DIR}/$(basename "${BASH_SOURCE[0]}")"

BACKEND="none"
TARGET_PATH=""
CURRENT_MODE=""
SUPPORTED_MODES=""
WRITABLE="0"

join_by_comma() {
    local IFS=,
    echo "$*"
}

resolve_backend() {
    BACKEND="none"
    TARGET_PATH=""
    CURRENT_MODE=""
    SUPPORTED_MODES=""
    WRITABLE="0"

    local ct_file=""
    if [[ -d "$POWER_SUPPLY_DIR" ]]; then
        for d in "$POWER_SUPPLY_DIR"/BAT*; do
            [[ -f "$d/charge_types" ]] || continue
            ct_file="$d/charge_types"
            break
        done
    fi

    if [[ -n "$ct_file" && -r "$ct_file" ]]; then
        BACKEND="charge_types"
        TARGET_PATH="$ct_file"
        local raw tok clean has_fast=0 has_normal=0 has_cons=0
        raw="$(cat "$ct_file" 2>/dev/null || true)"
        for tok in $raw; do
            clean="${tok#[}"
            clean="${clean%]}"
            case "$clean" in
                Fast)
                    has_fast=1
                    if [[ "$tok" == \[*\] ]]; then CURRENT_MODE="fast"; fi
                    ;;
                Standard)
                    has_normal=1
                    if [[ "$tok" == \[*\] ]]; then CURRENT_MODE="normal"; fi
                    ;;
                Long_Life|Conservation)
                    has_cons=1
                    if [[ "$tok" == \[*\] ]]; then CURRENT_MODE="conservation"; fi
                    ;;
            esac
        done
        local modes=()
        [[ "$has_fast" -eq 1 ]] && modes+=("fast")
        [[ "$has_normal" -eq 1 ]] && modes+=("normal")
        [[ "$has_cons" -eq 1 ]] && modes+=("conservation")
        if [[ ${#modes[@]} -gt 0 ]]; then
            SUPPORTED_MODES="$(join_by_comma "${modes[@]}")"
        fi
        [[ -w "$ct_file" ]] && WRITABLE="1"
        return 0
    fi

    local cons_file=""
    if [[ -d "$IDEAPAD_DIR" ]]; then
        for d in "$IDEAPAD_DIR"/VPC*; do
            [[ -f "$d/conservation_mode" ]] || continue
            cons_file="$d/conservation_mode"
            break
        done
    fi

    if [[ -n "$cons_file" && -r "$cons_file" ]]; then
        BACKEND="ideapad_conservation"
        TARGET_PATH="$cons_file"
        local val
        val="$(tr -d ' \r\n' < "$cons_file" 2>/dev/null || echo 0)"
        CURRENT_MODE="normal"
        if [[ "$val" == "1" ]]; then
            CURRENT_MODE="conservation"
        fi
        SUPPORTED_MODES="normal,conservation"
        [[ -w "$cons_file" ]] && WRITABLE="1"
        return 0
    fi

    local thresh_file=""
    if [[ -d "$POWER_SUPPLY_DIR" ]]; then
        for d in "$POWER_SUPPLY_DIR"/BAT*; do
            [[ -f "$d/charge_control_end_threshold" ]] || continue
            thresh_file="$d/charge_control_end_threshold"
            break
        done
    fi

    if [[ -n "$thresh_file" && -r "$thresh_file" ]]; then
        BACKEND="threshold"
        TARGET_PATH="$thresh_file"
        local th
        th="$(tr -d ' \r\n' < "$thresh_file" 2>/dev/null || echo 100)"
        if [[ "$th" =~ ^[0-9]+$ ]] && (( th < 95 )); then
            CURRENT_MODE="conservation"
        else
            CURRENT_MODE="normal"
        fi
        SUPPORTED_MODES="normal,conservation"
        [[ -w "$thresh_file" ]] && WRITABLE="1"
        return 0
    fi
}

mode_supported() {
    local mode="$1"
    [[ ",$SUPPORTED_MODES," == *",$mode,"* ]]
}

payload_for_mode() {
    local mode="$1"
    case "$BACKEND" in
        charge_types)
            local raw tok clean
            raw="$(cat "$TARGET_PATH" 2>/dev/null || true)"
            case "$mode" in
                fast) echo "Fast" ;;
                normal) echo "Standard" ;;
                conservation)
                    for tok in $raw; do
                        clean="${tok#[}"; clean="${clean%]}"
                        if [[ "$clean" == "Conservation" || "$clean" == "Long_Life" ]]; then
                            echo "$clean"
                            return 0
                        fi
                    done
                    echo "Long_Life"
                    ;;
            esac
            ;;
        ideapad_conservation)
            if [[ "$mode" == "conservation" ]]; then
                echo "1"
            else
                echo "0"
            fi
            ;;
        threshold)
            if [[ "$mode" == "conservation" ]]; then
                echo "80"
            else
                echo "100"
            fi
            ;;
    esac
}

cmd_probe() {
    resolve_backend
    local avail=0
    if [[ "$BACKEND" != "none" && -n "$SUPPORTED_MODES" ]]; then
        avail=1
    fi
    printf 'AVAILABLE=%s\tMODE=%s\tMODES=%s\tBACKEND=%s\tWRITABLE=%s\tTARGET=%s\n' \
        "$avail" "$CURRENT_MODE" "$SUPPORTED_MODES" "$BACKEND" "$WRITABLE" "$TARGET_PATH"
}

write_mode_directly() {
    local mode="$1"
    local payload
    payload="$(payload_for_mode "$mode")"
    if [[ -z "$payload" || -z "$TARGET_PATH" ]]; then
        echo "ERROR: Invalid battery charge target" >&2
        return 1
    fi
    printf '%s\n' "$payload" > "$TARGET_PATH"
}

cmd_set() {
    local mode="${1:-}"
    local allow_pkexec="${2:-1}"
    case "$mode" in
        fast|normal|conservation) ;;
        *)
            echo "ERROR: Invalid charge mode '$mode' (expected fast|normal|conservation)" >&2
            return 2
            ;;
    esac

    resolve_backend
    if [[ "$BACKEND" == "none" || -z "$SUPPORTED_MODES" ]]; then
        echo "ERROR: Battery charging mode sysfs interface unavailable" >&2
        return 1
    fi
    if ! mode_supported "$mode"; then
        echo "ERROR: Charge mode '$mode' unsupported by backend '$BACKEND' (supported: $SUPPORTED_MODES)" >&2
        return 3
    fi

    if [[ -w "$TARGET_PATH" ]]; then
        write_mode_directly "$mode"
        cmd_probe
        return 0
    fi

    if [[ "$allow_pkexec" -eq 0 ]]; then
        echo "ERROR: Sysfs path '$TARGET_PATH' requires elevated privileges" >&2
        return 4
    fi

    if ! command -v "$PKEXEC_BIN" >/dev/null 2>&1; then
        echo "ERROR: pkexec unavailable to update $TARGET_PATH" >&2
        return 1
    fi

    "$PKEXEC_BIN" "$SELF_PATH" --apply-root "$mode"
    cmd_probe
}

cmd_apply_root() {
    local mode="${1:-}"
    case "$mode" in
        fast|normal|conservation) ;;
        *)
            echo "ERROR: Invalid charge mode '$mode'" >&2
            return 2
            ;;
    esac
    if [[ "${EUID:-$(id -u)}" -ne 0 && "${MARATHON_ALLOW_UNPRIV_WRITE:-0}" != "1" ]]; then
        echo "ERROR: --apply-root must be invoked as root" >&2
        return 4
    fi
    # Canonical sysfs directories only under --apply-root
    if [[ "${MARATHON_ALLOW_UNPRIV_WRITE:-0}" != "1" ]]; then
        POWER_SUPPLY_DIR="/sys/class/power_supply"
        IDEAPAD_DIR="/sys/bus/platform/drivers/ideapad_acpi"
    fi
    resolve_backend
    if [[ "$BACKEND" == "none" || -z "$SUPPORTED_MODES" ]]; then
        echo "ERROR: Battery charging mode interface unavailable" >&2
        return 1
    fi
    if ! mode_supported "$mode"; then
        echo "ERROR: Charge mode '$mode' unsupported (supported: $SUPPORTED_MODES)" >&2
        return 3
    fi
    write_mode_directly "$mode"
}

action="${1:-probe}"
case "$action" in
    probe)
        cmd_probe
        ;;
    set)
        mode_arg="${2:-}"
        no_pk="${3:-}"
        allow_pk=1
        if [[ "$no_pk" == "--no-pkexec" ]]; then
            allow_pk=0
        fi
        cmd_set "$mode_arg" "$allow_pk"
        ;;
    --apply-root)
        cmd_apply_root "${2:-}"
        ;;
    --help|-h)
        cat <<'EOF'
Usage:
  battery-charge-ctl.sh probe
  battery-charge-ctl.sh set <fast|normal|conservation> [--no-pkexec]
EOF
        ;;
    *)
        echo "ERROR: Unknown command '$action'" >&2
        exit 2
        ;;
esac
