#!/usr/bin/env bash
# MARATHON Tactical — Standard XDG Dotfiles Installer for CachyOS / Arch Linux
# Installs cleanly into ~/.config/hypr/ and ~/.config/quickshell/ with full
# automatic backups before replacement and complete rollback support.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

source "$SCRIPT_DIR/profile-common.sh"

DRY_RUN=0
AUTO_YES=0
APPLY_APP_THEMES=1
INSTALL_DEPS=1
DEPS_ONLY=0

usage() {
    cat <<'EOF'
MARATHON Tactical — Standard Dotfiles Installer (CachyOS / Hyprland Lua + Quickshell)

Usage:
  bash scripts/install.sh [--dry-run] [--install-deps] [--no-deps] [--deps-only] [--apply-app-themes | --no-app-themes] [--yes] [--help]

Options:
  --dry-run           Print planned operations, backups, and dependency status without writing files.
  --install-deps      Automatically download and install missing packages from scripts/packages-cachyos.txt (default).
  --no-deps           Skip automatic package installation and only deploy the dotfiles.
  --deps-only         Only check and install missing packages from scripts/packages-cachyos.txt.
  --apply-app-themes  Deploy styled external app configs with automatic backup (default).
  --no-app-themes     Skip deploying external app configs (~/.config/ghostty, kitty, gtk, qt6ct, etc.).
  --yes               Skip interactive confirmation prompt.
  --help              Show this help message.

Safety Guarantees:
  - Installs dotfiles into ~/.config/hypr/ and ~/.config/quickshell/.
  - Atomically stages all files first and backs up any existing ~/.config/hypr/ and ~/.config/quickshell/
    to ~/.config/marathon-tactical-backups/<timestamp>-<id>/ before replacement.
  - Deployments of external app themes create separate backups in ~/.config/marathon-tactical-app-backups/.
  - Uses `pacman -S --needed` (and paru/yay for AUR); never runs `pacman -Rns` or full system upgrade.
  - Never modifies system display managers, active sessions, or sshd.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        --install-deps)
            INSTALL_DEPS=1
            shift
            ;;
        --no-deps)
            INSTALL_DEPS=0
            shift
            ;;
        --deps-only)
            INSTALL_DEPS=1
            DEPS_ONLY=1
            shift
            ;;
        --apply-app-themes)
            APPLY_APP_THEMES=1
            shift
            ;;
        --no-app-themes)
            APPLY_APP_THEMES=0
            shift
            ;;
        --yes|-y)
            AUTO_YES=1
            shift
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            echo "ERROR: Unknown option '$1'" >&2
            usage >&2
            exit 2
            ;;
    esac
done

profile_paths

log() {
    printf '[MARATHON] %s\n' "$*"
}

log "Repository source : $REPO_ROOT"
log "Hyprland target   : $HYPR_DIR"
log "Quickshell target : $QUICKSHELL_DIR"
log "Backups archive   : $BACKUP_ROOT"
if [[ "$APPLY_APP_THEMES" -eq 1 ]]; then
    log "App themes deploy : enabled (backup to $APP_BACKUP_ROOT; pass --no-app-themes to skip)"
else
    log "App themes deploy : skipped (--no-app-themes)"
fi

# Verify required source directories and root entrypoint exist
for d in ui shell hypr design apps scripts; do
    if [[ ! -d "$REPO_ROOT/$d" ]]; then
        echo "ERROR: Missing source directory '$REPO_ROOT/$d'" >&2
        exit 1
    fi
done
if [[ ! -f "$REPO_ROOT/shell.qml" ]]; then
    echo "ERROR: Missing root shell entrypoint '$REPO_ROOT/shell.qml'" >&2
    exit 1
fi

if [[ "$DEPS_ONLY" -eq 1 ]]; then
    install_missing_dependencies "$REPO_ROOT/scripts/packages-cachyos.txt" "$DRY_RUN"
    exit 0
fi

# Non-destructive dependency & Hyprland version audit
check_cmd() {
    local cmd="$1"
    local role="$2"
    if command -v "$cmd" >/dev/null 2>&1; then
        printf '  [OK]   %-14s (%s) -> %s\n' "$cmd" "$role" "$(command -v "$cmd")"
    else
        printf '  [MISS] %-14s (%s)\n' "$cmd" "$role"
    fi
}

log "Checking target binaries (read-only)..."
check_cmd Hyprland "compositor (required)"
check_cmd hyprctl "Hyprland IPC"
check_cmd quickshell "shell runtime (required)"
check_cmd qs "Quickshell IPC CLI"
check_cmd hyprlock "PAM lockscreen"
check_cmd wpctl "PipeWire CLI"
check_cmd brightnessctl "Backlight CLI"
check_cmd nmcli "NetworkManager CLI"
check_cmd busctl "D-Bus probe"
check_cmd grim "Wayland screenshot (optional)"
check_cmd slurp "Region selector (optional)"
check_cmd satty "Screenshot annotator (optional)"
check_cmd cliphist "Clipboard history (optional)"
check_cmd wl-copy "Clipboard copy (optional)"
check_cmd hyprpicker "Color picker (optional)"
check_cmd hypridle "Idle lock daemon (optional)"
check_cmd hyprsunset "Night light (optional)"
check_cmd ghostty "Primary terminal (optional)"
check_cmd btop "TUI monitor (optional)"
check_cmd yazi "TUI file manager (optional)"

if command -v Hyprland >/dev/null 2>&1 && command -v timeout >/dev/null 2>&1; then
    hypr_ver="$(timeout 5 Hyprland --version 2>/dev/null | head -n 1 || true)"
    log "Detected compositor: ${hypr_ver:-unknown}"
    if [[ "$hypr_ver" =~ 0\.([0-9]+) ]]; then
        minor="${BASH_REMATCH[1]}"
        if (( minor < 55 )); then
            log "WARNING: Hyprland < 0.55 detected. Native hyprland.lua requires Hyprland 0.55+."
        fi
    fi
fi

if [[ "$DRY_RUN" -eq 0 && "$AUTO_YES" -eq 0 ]]; then
    printf '\nInstall MARATHON Tactical dotfiles into %s and %s (backing up existing configs first)? [y/N] ' "$HYPR_DIR" "$QUICKSHELL_DIR"
    read -r reply || reply=''
    if [[ ! "$reply" =~ ^[Yy]$ ]]; then
        log "Installation cancelled by user. Zero changes applied."
        exit 0
    fi
fi

if [[ "$INSTALL_DEPS" -eq 1 ]]; then
    install_missing_dependencies "$REPO_ROOT/scripts/packages-cachyos.txt" "$DRY_RUN"
fi

XDG_DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
CURSOR_SRC="${REPO_ROOT}/design/cursors/GeometricLime"
CURSOR_DST="${XDG_DATA_DIR}/icons/GeometricLime"

if [[ "$DRY_RUN" -eq 1 ]]; then
    log "DRY-RUN: stage hypr/ -> $HYPR_DIR and shell.qml, ui, shell, design, apps, scripts -> $QUICKSHELL_DIR."
    if [[ -d "$CURSOR_SRC" ]]; then
        log "DRY-RUN: install ergonomic cursor theme -> $CURSOR_DST"
    fi
    if [[ -d "$HYPR_DIR" || -d "$QUICKSHELL_DIR" ]]; then
        log "DRY-RUN: back up existing configs to $BACKUP_ROOT/<timestamp>-<id> before replacement."
    else
        log "DRY-RUN: no pre-existing hypr/ or quickshell/ directories to back up."
    fi
else
    mkdir -p "$XDG_CONFIG_HOME"
    stage_root="$(mktemp -d "$XDG_CONFIG_HOME/.marathon-stage.XXXXXXXX")"
    backup=''
    moved_hypr=0
    moved_qs=0
    installed_hypr=0
    installed_qs=0
    cleanup() {
        local status=$?
        trap - EXIT
        if [[ -n "$stage_root" && -d "$stage_root" && ! -L "$stage_root" ]]; then
            rm -rf -- "${stage_root:?}"
        fi
        if [[ "$status" -ne 0 || "$installed_hypr" -eq 0 || "$installed_qs" -eq 0 ]]; then
            if [[ "$moved_hypr" -eq 1 ]]; then
                if [[ "$installed_hypr" -eq 1 && -d "$HYPR_DIR" && ! -L "$HYPR_DIR" ]]; then
                    rm -rf -- "${HYPR_DIR:?}"
                fi
                if [[ ! -e "$HYPR_DIR" && -n "$backup" && -d "$backup/hypr" ]]; then
                    mv -- "$backup/hypr" "$HYPR_DIR"
                fi
            fi
            if [[ "$moved_qs" -eq 1 ]]; then
                if [[ "$installed_qs" -eq 1 && -d "$QUICKSHELL_DIR" && ! -L "$QUICKSHELL_DIR" ]]; then
                    rm -rf -- "${QUICKSHELL_DIR:?}"
                fi
                if [[ ! -e "$QUICKSHELL_DIR" && -n "$backup" && -d "$backup/quickshell" ]]; then
                    mv -- "$backup/quickshell" "$QUICKSHELL_DIR"
                fi
            fi
            if [[ -n "$backup" && -d "$backup" && ! -f "$backup/.ready" ]]; then
                rmdir -- "$backup" 2>/dev/null || true
            fi
        fi
        exit "$status"
    }
    trap cleanup EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM

    stage_hypr="$stage_root/hypr"
    stage_qs="$stage_root/quickshell"
    mkdir -p -- "$stage_qs"
    cp -a -- "$REPO_ROOT/hypr" "$stage_hypr"
    cp -a -- "$REPO_ROOT/shell.qml" "$stage_qs/shell.qml"
    for d in ui shell design apps scripts; do
        cp -a -- "$REPO_ROOT/$d" "$stage_qs/$d"
    done

    if [[ -f "$REPO_ROOT/settings.json" ]]; then
        cp -- "$REPO_ROOT/settings.json" "$stage_qs/settings.json"
    fi

    # Preserve existing MARATHON user state on upgrades (never follow symlinks)
    if [[ -d "$QUICKSHELL_DIR" ]]; then
        for relative in settings.json scratchpad.txt apps/generated; do
            if [[ -e "$QUICKSHELL_DIR/$relative" ]]; then
                [[ ! -L "$QUICKSHELL_DIR/$relative" ]] || {
                    log "ERROR: Refusing symlinked user data: $QUICKSHELL_DIR/$relative"; exit 1;
                }
                if [[ -d "$QUICKSHELL_DIR/$relative" ]]; then
                    cp -a -- "$QUICKSHELL_DIR/$relative/." "$stage_qs/$relative/"
                else
                    cp -a -- "$QUICKSHELL_DIR/$relative" "$stage_qs/$relative"
                fi
            fi
        done
    fi

    if [[ -d "$HYPR_DIR" && -e "$HYPR_DIR/user-settings.lua" ]]; then
        [[ ! -L "$HYPR_DIR/user-settings.lua" ]] || {
            log "ERROR: Refusing symlinked user data: $HYPR_DIR/user-settings.lua"; exit 1;
        }
        if grep -qF "MARATHON Tactical" "$HYPR_DIR/user-settings.lua" 2>/dev/null || \
           { [[ -f "$HYPR_DIR/hyprland.lua" ]] && grep -qF "MARATHON Tactical" "$HYPR_DIR/hyprland.lua" 2>/dev/null; }; then
            cp -a -- "$HYPR_DIR/user-settings.lua" "$stage_hypr/user-settings.lua"
        fi
    fi

    chmod 0755 "$stage_qs"/scripts/*.sh

    if [[ -d "$HYPR_DIR" || -d "$QUICKSHELL_DIR" ]]; then
        mkdir -p "$BACKUP_ROOT"
        backup="$(mktemp -d "$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)-XXXXXXXX")"
        had_hypr=0
        had_qs=0
        if [[ -d "$HYPR_DIR" ]]; then
            mv -- "$HYPR_DIR" "$backup/hypr"
            had_hypr=1
            moved_hypr=1
        fi
        if [[ -d "$QUICKSHELL_DIR" ]]; then
            mv -- "$QUICKSHELL_DIR" "$backup/quickshell"
            had_qs=1
            moved_qs=1
        fi
        write_backup_manifest "$backup" "$had_hypr" "$had_qs"
        log "Previous configs backed up: $backup"
    fi

    mv -- "$stage_hypr" "$HYPR_DIR"
    installed_hypr=1
    mv -- "$stage_qs" "$QUICKSHELL_DIR"
    installed_qs=1
    rm -rf -- "${stage_root:?}"
    stage_root=''

    if [[ -d "$CURSOR_SRC" && ! -L "$XDG_DATA_DIR" ]]; then
        icons_dir="${XDG_DATA_DIR}/icons"
        mkdir -p -- "$icons_dir"
        if [[ ! -L "$icons_dir" ]]; then
            cursor_stage="$(mktemp -d "${icons_dir}/.marathon-cursor.XXXXXXXX")"
            cp -a -- "${CURSOR_SRC}/." "${cursor_stage}/"
            if [[ -L "$CURSOR_DST" ]]; then
                rm -f -- "$CURSOR_DST"
            elif [[ -d "$CURSOR_DST" ]]; then
                rm -rf -- "${CURSOR_DST:?}"
            fi
            mv -- "$cursor_stage" "$CURSOR_DST"
            log "Ergonomic cursor theme installed: $CURSOR_DST"
        fi
    fi
fi

if [[ "$APPLY_APP_THEMES" -eq 1 ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
        "$BASH" "$REPO_ROOT/scripts/apply-themes.sh" --dry-run
    else
        "$BASH" "$QUICKSHELL_DIR/scripts/apply-themes.sh" --yes
    fi
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
    log "DRY-RUN complete. No files were created or modified."
else
    log "Dotfiles installation COMPLETE."
    log "Next steps on CachyOS:"
    log "  1. Run diagnostics: bash $REPO_ROOT/scripts/doctor.sh"
    log "  2. Launch Quickshell inside Hyprland: quickshell (or bash $QUICKSHELL_DIR/scripts/shell-ctl.sh start)"
    log "     or start a full Hyprland desktop session from TTY: Hyprland"
    log "  3. Full rollback (configs + app themes): bash $REPO_ROOT/scripts/uninstall.sh --restore-backup"
    if [[ "$APPLY_APP_THEMES" -eq 0 ]]; then
        log "  4. Optional: deploy styled app configs (with backup/restore):"
        log "     bash $QUICKSHELL_DIR/scripts/apply-themes.sh --dry-run"
    fi
fi
