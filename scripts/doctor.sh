#!/usr/bin/env bash
# MARATHON Tactical — Read-Only CachyOS Environment & Safety Diagnostics

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
HYPR_DIR="${XDG_CONFIG_HOME}/hypr"
QUICKSHELL_DIR="${XDG_CONFIG_HOME}/quickshell"
BACKUP_ROOT="${XDG_CONFIG_HOME}/marathon-tactical-backups"

printf '====================================================================\n'
printf 'MARATHON Tactical // CachyOS & Wayland Diagnostics (read-only)\n'
printf '====================================================================\n'

printf '\n[1] OS & Runtime Environment\n'
if [[ -f /etc/os-release ]]; then
    grep -E '^(NAME|PRETTY_NAME|VERSION_ID)=' /etc/os-release || true
else
    uname -a
fi
printf '  XDG_SESSION_TYPE=%s\n' "${XDG_SESSION_TYPE:-unset}"
printf '  WAYLAND_DISPLAY=%s\n' "${WAYLAND_DISPLAY:-unset}"
printf '  HYPRLAND_INSTANCE_SIGNATURE=%s\n' "${HYPRLAND_INSTANCE_SIGNATURE:-unset}"

printf '\n[2] Remote Access Preservation (sshd)\n'
if command -v systemctl >/dev/null 2>&1; then
    printf '  sshd: %s\n' "$(systemctl is-active sshd 2>/dev/null || echo inactive/unknown)"
else
    printf '  systemctl not available\n'
fi

printf '\n[3] Required & Optional Binaries\n'
for cmd in Hyprland hyprctl quickshell qs hyprlock hypridle hyprpicker hyprsunset wpctl pactl brightnessctl nmcli bluetoothctl upower busctl notify-send grim slurp satty cliphist wl-copy wl-paste ghostty kitty alacritty btop yazi starship fastfetch mpv imv zathura qt6ct python3; do
    if command -v "$cmd" >/dev/null 2>&1; then
        ver='installed (version probe skipped: timeout unavailable)'
        if command -v timeout >/dev/null 2>&1; then
            ver="$(timeout 5 "$cmd" --version 2>/dev/null | head -n 1 || echo 'installed (version unavailable)')"
        fi
        printf '  [OK]   %-14s %s\n' "$cmd" "$ver"
    else
        printf '  [MISS] %-14s not in PATH\n' "$cmd"
    fi
done

printf '\n[4] Notification Daemon Conflict Check (org.freedesktop.Notifications)\n'
if command -v busctl >/dev/null 2>&1; then
    owner="$(busctl --user --timeout=2 call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus NameHasOwner s org.freedesktop.Notifications 2>/dev/null || echo probe-failed)"
    if [[ "$owner" == "b true" ]]; then
        owner_detail="unknown"
        owner_name="$(busctl --user --timeout=2 call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetNameOwner s org.freedesktop.Notifications 2>/dev/null | sed -n 's/^s "\(.*\)"$/\1/p' || true)"
        owner_is_marathon=0
        if [[ -n "$owner_name" ]]; then
            owner_pid="$(busctl --user --timeout=2 call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetConnectionUnixProcessID s "$owner_name" 2>/dev/null | sed -n 's/^u \([0-9]*\)$/\1/p' || true)"
            if [[ -n "$owner_pid" && -r "/proc/$owner_pid/comm" ]]; then
                owner_comm="$(tr -d '\r\n' < "/proc/$owner_pid/comm" 2>/dev/null || true)"
                owner_detail="${owner_comm:-pid} (PID ${owner_pid}, ${owner_name})"
                if [[ "$owner_comm" == "quickshell" && -r "/proc/$owner_pid/cmdline" ]]; then
                    owner_cmd="$(tr '\0' ' ' < "/proc/$owner_pid/cmdline" 2>/dev/null || true)"
                    if [[ "$owner_cmd" == *"$QUICKSHELL_DIR/shell.qml"* || "$owner_cmd" == *"$REPO_ROOT/shell.qml"* ]]; then
                        owner_is_marathon=1
                    fi
                fi
            elif [[ -n "$owner_pid" ]]; then
                owner_detail="PID ${owner_pid} (${owner_name})"
            else
                owner_detail="$owner_name"
            fi
        fi
        if [[ "$owner_is_marathon" -eq 1 ]]; then
            printf '  [OK]   org.freedesktop.Notifications owned by MARATHON: %s\n' "$owner_detail"
        else
            printf '  [WARN] org.freedesktop.Notifications already owned by: %s\n' "$owner_detail"
            printf '         MARATHON NotificationsAdapter will disable NotificationServer instead of fighting.\n'
        fi
    elif [[ "$owner" == "b false" ]]; then
        printf '  [OK]   org.freedesktop.Notifications is unowned -> ready for MARATHON NotificationServer.\n'
    else
        printf '  [FAIL] D-Bus ownership probe failed; do not claim the notification service.\n'
    fi
fi

printf '\n[5] Verified Open-Source Fonts\n'
if command -v fc-list >/dev/null 2>&1; then
    for fam in "JetBrains Mono" "Space Grotesk" "Space Mono" "Inter"; do
        count="$(fc-list ":family=${fam}" file 2>/dev/null | wc -l || echo 0)"
        printf '  %-16s matched font files: %s\n' "$fam" "$count"
    done
fi

printf '\n[6] Standard Dotfiles & Backup Status\n'
printf '  Repo path            : %s\n' "$REPO_ROOT"
printf '  Hyprland config dir  : %s (%s)\n' "$HYPR_DIR" "$([[ -f "$HYPR_DIR/hyprland.lua" ]] && echo 'hyprland.lua present' || { [[ -d "$HYPR_DIR" ]] && echo present || echo absent; })"
printf '  Quickshell config dir: %s (%s)\n' "$QUICKSHELL_DIR" "$([[ -f "$QUICKSHELL_DIR/shell.qml" ]] && echo 'shell.qml present' || { [[ -d "$QUICKSHELL_DIR" ]] && echo present || echo absent; })"
printf '  Backup archive root  : %s (%s)\n' "$BACKUP_ROOT" "$([[ -d "$BACKUP_ROOT" ]] && echo present || echo none yet)"

printf '\n[7] Repository Static & Test Checks\n'
if command -v python3 >/dev/null 2>&1; then
    (cd "$REPO_ROOT" && python3 scripts/check_qml.py)
    (cd "$REPO_ROOT" && python3 tests/test_contracts_and_assets.py)
else
    echo "  python3 not installed"
fi

printf '\n[8] System Themes & Battery Charge Control (read-only)\n'
if [[ -x "$REPO_ROOT/scripts/battery-charge-ctl.sh" ]]; then
    printf '  Battery control probe: %s\n' "$("$REPO_ROOT/scripts/battery-charge-ctl.sh" probe 2>/dev/null || echo unavailable)"
fi
sddm_active="$(grep -hE '^Current=' /etc/sddm.conf.d/*.conf 2>/dev/null | tail -n 1 | cut -d= -f2 || echo unset)"
printf '  SDDM active theme    : %s (marathon-tactical installed: %s)\n' \
    "${sddm_active:-unset}" \
    "$([[ -f /usr/share/sddm/themes/marathon-tactical/Main.qml ]] && echo yes || echo no)"
ply_active="$(sed -n 's/^Theme=//p' /etc/plymouth/plymouthd.conf 2>/dev/null | head -n 1 || echo unset)"
printf '  Plymouth active theme: %s (marathon-tactical installed: %s)\n' \
    "${ply_active:-unset}" \
    "$([[ -f /usr/share/plymouth/themes/marathon-tactical/marathon-tactical.plymouth ]] && echo yes || echo no)"
printf '  Battery udev rule    : %s\n' "$([[ -f /etc/udev/rules.d/99-marathon-battery.rules ]] && echo installed || echo absent)"
cursor_dir="${XDG_DATA_HOME:-$HOME/.local/share}/icons/GeometricLime"
printf '  GeometricLime cursor : %s (hyprcursors: %s)\n' \
    "$([[ -f "$cursor_dir/cursors/default" ]] && echo installed || echo absent)" \
    "$([[ -f "$cursor_dir/hyprcursors/default.hlc" ]] && echo yes || echo no)"

