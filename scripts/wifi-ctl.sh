#!/usr/bin/env bash
# MARATHON Tactical — Safe Wi-Fi Connection Helper (reads secrets from stdin only)
# Never passes Wi-Fi passphrases in command-line arguments.

set -euo pipefail

export LC_ALL=C
export LANG=C

usage() {
    cat <<'EOF'
Usage:
  wifi-ctl.sh connect --ssid <ssid> [--ifname <dev>] [--hidden]   (reads passphrase from stdin)
  wifi-ctl.sh forget --ssid <ssid>
  wifi-ctl.sh autoconnect --ssid <ssid> --enabled <yes|no>
EOF
}

if [[ $# -lt 1 ]]; then
    usage >&2
    exit 2
fi

CMD="$1"
shift

SSID=""
IFNAME=""
HIDDEN=0
ENABLED="yes"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --ssid)
            SSID="${2:-}"
            shift 2
            ;;
        --ifname)
            IFNAME="${2:-}"
            shift 2
            ;;
        --hidden)
            HIDDEN=1
            shift
            ;;
        --enabled)
            ENABLED="${2:-yes}"
            shift 2
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            exit 2
            ;;
    esac
done

if [[ -z "$SSID" ]]; then
    echo "SSID is required" >&2
    exit 2
fi

if ! command -v nmcli >/dev/null 2>&1; then
    echo "nmcli not found" >&2
    exit 127
fi

case "$CMD" in
    forget)
        nmcli connection delete id "$SSID"
        ;;
    autoconnect)
        case "$ENABLED" in
            yes|true|1|on) AUTO_VAL="yes" ;;
            no|false|0|off) AUTO_VAL="no" ;;
            *) echo "Invalid --enabled value: $ENABLED" >&2; exit 2 ;;
        esac
        nmcli connection modify id "$SSID" connection.autoconnect "$AUTO_VAL"
        ;;
    connect)
        IFS= read -r PASSPHRASE || PASSPHRASE=""
        PW_FILE=""
        CREATED_PROFILE=0
        cleanup() {
            if [[ -n "$PW_FILE" && -e "$PW_FILE" ]]; then
                rm -f -- "$PW_FILE"
            fi
        }
        trap cleanup EXIT

        if [[ "$HIDDEN" -eq 1 ]]; then
            nmcli device wifi rescan ssid "$SSID" >/dev/null 2>&1 || true
        fi

        # Check if an 802-11-wireless connection profile with this exact name exists
        EXISTING=0
        EXISTING_TYPE="$(nmcli -g connection.type connection show id "$SSID" 2>/dev/null || true)"
        if [[ "$EXISTING_TYPE" == "802-11-wireless" ]]; then
            EXISTING=1
        fi

        if [[ "$EXISTING" -eq 0 ]]; then
            ADD_ARGS=(nmcli connection add type wifi con-name "$SSID" ssid "$SSID" connection.autoconnect yes)
            if [[ -n "$IFNAME" ]]; then
                ADD_ARGS+=(ifname "$IFNAME")
            fi
            if [[ "$HIDDEN" -eq 1 ]]; then
                ADD_ARGS+=(wifi.hidden yes)
            fi
            if [[ -n "$PASSPHRASE" ]]; then
                ADD_ARGS+=(wifi-sec.key-mgmt wpa-psk)
            fi
            "${ADD_ARGS[@]}" >/dev/null
            CREATED_PROFILE=1
        else
            nmcli connection modify id "$SSID" connection.autoconnect yes >/dev/null 2>&1 || true
            if [[ -n "$PASSPHRASE" ]]; then
                nmcli connection modify id "$SSID" wifi-sec.key-mgmt wpa-psk >/dev/null 2>&1 || true
            fi
        fi

        UP_ARGS=(nmcli connection up id "$SSID")
        if [[ -n "$IFNAME" ]]; then
            UP_ARGS+=(ifname "$IFNAME")
        fi

        if [[ -n "$PASSPHRASE" ]]; then
            umask 077
            PW_FILE="$(mktemp)"
            printf '802-11-wireless-security.psk:%s\n' "$PASSPHRASE" > "$PW_FILE"
            UP_ARGS+=(passwd-file "$PW_FILE")
        fi

        set +e
        UP_OUT="$("${UP_ARGS[@]}" 2>&1)"
        UP_RC=$?
        set -e

        if [[ "$UP_RC" -ne 0 ]]; then
            if [[ "$CREATED_PROFILE" -eq 1 ]]; then
                nmcli connection delete id "$SSID" >/dev/null 2>&1 || true
            fi
            printf '%s\n' "$UP_OUT" >&2
            exit "$UP_RC"
        fi
        printf '%s\n' "$UP_OUT"
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac
