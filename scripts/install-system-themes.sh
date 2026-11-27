#!/usr/bin/env bash
# MARATHON Tactical — Opt-In System Installer for SDDM, Plymouth & Battery Udev Rule
# Never runs silently inside scripts/install.sh; creates timestamped backups before changes.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SDDM_SRC="${REPO_ROOT}/system/sddm/marathon-tactical"
PLYMOUTH_SRC="${REPO_ROOT}/system/plymouth/marathon-tactical"

MODE="apply"
DRY_RUN=0
ASSUME_YES=0
DO_SDDM=1
DO_PLYMOUTH=1
DO_BATTERY_UDEV=0
TARGET_ROOT="/"

usage() {
    cat <<'EOF'
Usage: scripts/install-system-themes.sh [OPTIONS]

Install or restore MARATHON Tactical system-wide themes (SDDM + Plymouth)
and optional passwordless wheel udev rule for battery charge limits.

Options:
  --apply           Back up current configs and install selected components (default)
  --restore         Restore latest backup from <root>/var/backups/marathon-tactical-system
  --dry-run         Show planned operations without modifying files
  --sddm-only       Only handle the SDDM login theme
  --plymouth-only   Only handle the Plymouth boot splash theme
  --battery-udev    Also install udev rule granting wheel write access to battery charge modes
  --root <dir>      Target root filesystem prefix (default: /, useful for sandboxed tests)
  --yes             Skip confirmation prompt
  -h, --help        Show this help message

Examples:
  bash scripts/install-system-themes.sh --dry-run
  sudo bash scripts/install-system-themes.sh --apply --battery-udev --yes
  sudo bash scripts/install-system-themes.sh --restore --yes
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --apply) MODE="apply"; shift ;;
        --restore) MODE="restore"; shift ;;
        --dry-run) DRY_RUN=1; shift ;;
        --sddm-only) DO_SDDM=1; DO_PLYMOUTH=0; shift ;;
        --plymouth-only) DO_SDDM=0; DO_PLYMOUTH=1; shift ;;
        --battery-udev) DO_BATTERY_UDEV=1; shift ;;
        --root)
            [[ $# -ge 2 ]] || { echo "ERROR: --root requires a path" >&2; exit 2; }
            TARGET_ROOT="$2"
            shift 2
            ;;
        --yes|-y) ASSUME_YES=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "ERROR: Unknown option: $1" >&2; usage >&2; exit 2 ;;
    esac
done

# Normalize root prefix cleanly ("" for /, else no trailing slash)
if [[ "$TARGET_ROOT" == "/" ]]; then
    PREFIX=""
else
    PREFIX="${TARGET_ROOT%/}"
fi

SDDM_THEME_DST="${PREFIX}/usr/share/sddm/themes/marathon-tactical"
SDDM_CONF_DIR="${PREFIX}/etc/sddm.conf.d"
SDDM_CONF_FILE="${SDDM_CONF_DIR}/99-zz-marathon-tactical.conf"
PLYMOUTH_THEME_DST="${PREFIX}/usr/share/plymouth/themes/marathon-tactical"
PLYMOUTH_CONF_DIR="${PREFIX}/etc/plymouth"
PLYMOUTH_CONF_FILE="${PLYMOUTH_CONF_DIR}/plymouthd.conf"
UDEV_RULE_DIR="${PREFIX}/etc/udev/rules.d"
UDEV_RULE_FILE="${UDEV_RULE_DIR}/99-marathon-battery.rules"
BACKUP_BASE="${PREFIX}/var/backups/marathon-tactical-system"

require_root_if_live() {
    if [[ "$DRY_RUN" -eq 0 && -z "$PREFIX" && "${EUID:-$(id -u)}" -ne 0 ]]; then
        echo "ERROR: Installing into / requires root privileges. Re-run with sudo or use --dry-run." >&2
        exit 1
    fi
}

confirm_action() {
    local prompt="$1"
    if [[ "$DRY_RUN" -eq 1 || "$ASSUME_YES" -eq 1 ]]; then
        return 0
    fi
    if [[ ! -t 0 ]]; then
        echo "ERROR: Non-interactive terminal; pass --yes to confirm." >&2
        exit 1
    fi
    printf '%s [y/N] ' "$prompt"
    local ans=""
    read -r ans || true
    case "$ans" in
        y|Y|yes|YES) return 0 ;;
        *) echo "Aborted."; exit 0 ;;
    esac
}

run_cmd() {
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[DRY-RUN] %s\n' "$*"
        return 0
    fi
    "$@"
}

copy_tree_files() {
    local src="$1"
    local dst="$2"
    if [[ ! -d "$src" ]]; then
        echo "ERROR: Missing source directory: $src" >&2
        exit 1
    fi
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[DRY-RUN] install directory %s -> %s\n' "$src" "$dst"
        return 0
    fi
    mkdir -p "$dst"
    find "$dst" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
    cp -a "${src}/." "${dst}/"
    chmod -R a+rX "${dst}"
}

write_udev_rule() {
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[DRY-RUN] write %s\n' "$UDEV_RULE_FILE"
        return 0
    fi
    mkdir -p "$UDEV_RULE_DIR"
    cat > "$UDEV_RULE_FILE" <<'EOF'
# MARATHON Tactical — Allow wheel users to change battery charging modes without pkexec prompt
ACTION=="add|change", SUBSYSTEM=="power_supply", KERNEL=="BAT*", ATTR{charge_types}=="*", RUN+="/usr/bin/chgrp wheel /sys%p/charge_types", RUN+="/usr/bin/chmod 0664 /sys%p/charge_types"
ACTION=="add|change", SUBSYSTEM=="power_supply", KERNEL=="BAT*", ATTR{charge_control_end_threshold}=="*", RUN+="/usr/bin/chgrp wheel /sys%p/charge_control_end_threshold", RUN+="/usr/bin/chmod 0664 /sys%p/charge_control_end_threshold"
ACTION=="add|change", SUBSYSTEM=="platform", DRIVER=="ideapad_acpi", RUN+="/usr/bin/chgrp wheel /sys%p/conservation_mode", RUN+="/usr/bin/chmod 0664 /sys%p/conservation_mode"
EOF
    chmod 0644 "$UDEV_RULE_FILE"
    if [[ -z "$PREFIX" ]] && command -v udevadm >/dev/null 2>&1; then
        udevadm control --reload-rules || true
        udevadm trigger --subsystem-match=power_supply --subsystem-match=platform || true
    fi
}

backup_configs() {
    local stamp backup_dir
    stamp="$(date +%Y%m%d-%H%M%S)-$$"
    backup_dir="${BACKUP_BASE}/${stamp}"
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[DRY-RUN] create backup snapshot in %s\n' "$backup_dir"
        return 0
    fi
    mkdir -p "${backup_dir}"
    if [[ -d "$SDDM_CONF_DIR" ]]; then
        mkdir -p "${backup_dir}/etc/sddm.conf.d"
        cp -a "${SDDM_CONF_DIR}/." "${backup_dir}/etc/sddm.conf.d/" || true
    fi
    if [[ -f "$PLYMOUTH_CONF_FILE" ]]; then
        mkdir -p "${backup_dir}/etc/plymouth"
        cp -a "$PLYMOUTH_CONF_FILE" "${backup_dir}/etc/plymouth/plymouthd.conf"
    fi
    if [[ -f "$UDEV_RULE_FILE" ]]; then
        mkdir -p "${backup_dir}/etc/udev/rules.d"
        cp -a "$UDEV_RULE_FILE" "${backup_dir}/etc/udev/rules.d/99-marathon-battery.rules"
    fi
    printf '%s\n' "$backup_dir" > "${BACKUP_BASE}/LATEST"
    printf 'Backup saved at: %s\n' "$backup_dir"
}

do_apply() {
    require_root_if_live
    confirm_action "Apply MARATHON Tactical system themes into ${PREFIX:-/}?"
    backup_configs

    if [[ "$DO_SDDM" -eq 1 ]]; then
        copy_tree_files "$SDDM_SRC" "$SDDM_THEME_DST"
        if [[ "$DRY_RUN" -eq 1 ]]; then
            printf '[DRY-RUN] write %s (Current=marathon-tactical)\n' "$SDDM_CONF_FILE"
        else
            mkdir -p "$SDDM_CONF_DIR"
            printf '[Theme]\nCurrent=marathon-tactical\n' > "$SDDM_CONF_FILE"
            chmod 0644 "$SDDM_CONF_FILE"
        fi
        printf 'SDDM theme installed: %s (%s)\n' "$SDDM_THEME_DST" "$SDDM_CONF_FILE"
    fi

    if [[ "$DO_PLYMOUTH" -eq 1 ]]; then
        copy_tree_files "$PLYMOUTH_SRC" "$PLYMOUTH_THEME_DST"
        if [[ -z "$PREFIX" ]]; then
            if command -v plymouth-set-default-theme >/dev/null 2>&1; then
                run_cmd plymouth-set-default-theme -R marathon-tactical
            else
                echo "WARNING: plymouth-set-default-theme not found; writing plymouthd.conf only." >&2
                if [[ "$DRY_RUN" -eq 0 ]]; then
                    mkdir -p "$PLYMOUTH_CONF_DIR"
                    printf '[Daemon]\nTheme=marathon-tactical\n' > "$PLYMOUTH_CONF_FILE"
                fi
            fi
        else
            if [[ "$DRY_RUN" -eq 1 ]]; then
                printf '[DRY-RUN] write %s (Theme=marathon-tactical)\n' "$PLYMOUTH_CONF_FILE"
            else
                mkdir -p "$PLYMOUTH_CONF_DIR"
                printf '[Daemon]\nTheme=marathon-tactical\n' > "$PLYMOUTH_CONF_FILE"
                chmod 0644 "$PLYMOUTH_CONF_FILE"
            fi
        fi
        printf 'Plymouth theme installed: %s (%s)\n' "$PLYMOUTH_THEME_DST" "$PLYMOUTH_CONF_FILE"
    fi

    if [[ "$DO_BATTERY_UDEV" -eq 1 ]]; then
        write_udev_rule
        printf 'Battery udev rule installed: %s\n' "$UDEV_RULE_FILE"
    fi
}

do_restore() {
    require_root_if_live
    confirm_action "Restore prior system SDDM/Plymouth configuration in ${PREFIX:-/}?"

    local latest=""
    if [[ -f "${BACKUP_BASE}/LATEST" ]]; then
        latest="$(tr -d '\r\n' < "${BACKUP_BASE}/LATEST")"
    fi

    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[DRY-RUN] remove %s and %s\n' "$SDDM_CONF_FILE" "$UDEV_RULE_FILE"
        printf '[DRY-RUN] remove %s and %s\n' "$SDDM_THEME_DST" "$PLYMOUTH_THEME_DST"
        printf '[DRY-RUN] restore configs from %s\n' "${latest:-<none>}"
        return 0
    fi

    rm -f "$SDDM_CONF_FILE" "$UDEV_RULE_FILE"
    [[ -d "$SDDM_THEME_DST" ]] && rm -rf "$SDDM_THEME_DST"
    [[ -d "$PLYMOUTH_THEME_DST" ]] && rm -rf "$PLYMOUTH_THEME_DST"

    if [[ -n "$latest" && -d "$latest" ]]; then
        if [[ -d "${latest}/etc/sddm.conf.d" ]]; then
            mkdir -p "$SDDM_CONF_DIR"
            cp -a "${latest}/etc/sddm.conf.d/." "${SDDM_CONF_DIR}/"
        fi
        if [[ -f "${latest}/etc/plymouth/plymouthd.conf" ]]; then
            mkdir -p "$PLYMOUTH_CONF_DIR"
            cp -a "${latest}/etc/plymouth/plymouthd.conf" "$PLYMOUTH_CONF_FILE"
            local prev_theme=""
            prev_theme="$(sed -n 's/^Theme=//p' "$PLYMOUTH_CONF_FILE" | head -n 1 || true)"
            if [[ -z "$PREFIX" && -n "$prev_theme" ]] && command -v plymouth-set-default-theme >/dev/null 2>&1; then
                plymouth-set-default-theme -R "$prev_theme"
            fi
        fi
        printf 'Restored configs from backup: %s\n' "$latest"
    else
        echo "No prior backup directory found under ${BACKUP_BASE}; removed MARATHON overrides only."
    fi

    if [[ -z "$PREFIX" ]] && command -v udevadm >/dev/null 2>&1; then
        udevadm control --reload-rules || true
    fi
}

case "$MODE" in
    apply) do_apply ;;
    restore) do_restore ;;
esac
