#!/usr/bin/env bash
# MARATHON Tactical — Standard Dotfiles Uninstaller & Rollback Script
# Removes or restores ~/.config/hypr/ and ~/.config/quickshell/ (plus pending app themes).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/profile-common.sh"

DRY_RUN=0
AUTO_YES=0
RESTORE_LATEST=0
KEEP_APP_THEMES=0

usage() {
    cat <<'EOF'
MARATHON Tactical — Dotfiles Uninstaller & Rollback

Usage:
  bash scripts/uninstall.sh [--dry-run] [--restore-backup] [--keep-app-themes] [--yes] [--help]

Options:
  --dry-run          Preview removals/restoration without modifying files.
  --restore-backup   Restore most recent backup from ~/.config/marathon-tactical-backups/ if available.
  --keep-app-themes  Do not restore pending backups from ~/.config/marathon-tactical-app-backups/.
  --yes              Skip confirmation prompt.
  --help             Show help.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) DRY_RUN=1; shift ;;
        --restore-backup) RESTORE_LATEST=1; shift ;;
        --keep-app-themes) KEEP_APP_THEMES=1; shift ;;
        --yes|-y) AUTO_YES=1; shift ;;
        --help|-h) usage; exit 0 ;;
        *) echo "ERROR: Unknown option '$1'" >&2; exit 2 ;;
    esac
done

profile_paths

# Validate recovery before removing or prompting, including in noninteractive mode.
latest=''
had_hypr=0
had_qs=0
if [[ "$RESTORE_LATEST" -eq 1 ]]; then
    latest="$(latest_profile_backup)" || {
        echo "ERROR: No valid dotfiles backup found in $BACKUP_ROOT. Nothing changed." >&2
        exit 1
    }
    read -r had_hypr had_qs < <(read_backup_manifest "$latest")
fi

run_or_dry() {
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[DRY-RUN] %s\n' "$*"
    else
        "$@"
    fi
}

echo "[MARATHON] Hyprland target dir   : $HYPR_DIR"
echo "[MARATHON] Quickshell target dir : $QUICKSHELL_DIR"
if [[ "$RESTORE_LATEST" -eq 1 ]]; then
    echo "[MARATHON] Backup snapshot       : $latest (HAD_HYPR=$had_hypr HAD_QUICKSHELL=$had_qs)"
fi

if [[ "$DRY_RUN" -eq 0 && "$AUTO_YES" -eq 0 ]]; then
    if [[ "$RESTORE_LATEST" -eq 1 ]]; then
        printf 'Restore previous dotfiles from %s (current configs will be backed up first)? [y/N] ' "$latest"
    else
        printf 'Remove MARATHON Tactical dotfiles (%s and %s)? [y/N] ' "$HYPR_DIR" "$QUICKSHELL_DIR"
    fi
    read -r reply || reply=''
    if [[ ! "$reply" =~ ^[Yy]$ ]]; then
        echo "[MARATHON] Cancelled. Nothing modified."
        exit 0
    fi
fi

# Restore pending external app-theme backups when removing MARATHON's quickshell/apps tree
# (so ~/.config/* never retains dangling symlinks to removed ~/.config/quickshell/apps files).
need_app_theme_unwind=0
if [[ "$KEEP_APP_THEMES" -eq 0 ]]; then
    if [[ "$RESTORE_LATEST" -eq 0 ]] || [[ "$had_qs" == "0" ]] || [[ ! -d "$latest/quickshell/apps" ]]; then
        need_app_theme_unwind=1
    fi
fi

APPLY_SCRIPT="$SCRIPT_DIR/apply-themes.sh"
if [[ ! -f "$APPLY_SCRIPT" && -f "$QUICKSHELL_DIR/scripts/apply-themes.sh" ]]; then
    APPLY_SCRIPT="$QUICKSHELL_DIR/scripts/apply-themes.sh"
fi

if [[ "$need_app_theme_unwind" -eq 1 ]] && has_pending_app_backup; then
    if [[ -f "$APPLY_SCRIPT" ]]; then
        if [[ "$DRY_RUN" -eq 1 ]]; then
            "$BASH" "$APPLY_SCRIPT" --restore --dry-run
        else
            while has_pending_app_backup; do
                "$BASH" "$APPLY_SCRIPT" --restore --yes
            done
        fi
    fi
fi

if [[ "$RESTORE_LATEST" -eq 1 ]]; then
    echo "[MARATHON] Restoring dotfiles snapshot $latest (current configs will be backed up first)"
    if [[ "$DRY_RUN" -eq 1 ]]; then
        if [[ -d "$HYPR_DIR" || -d "$QUICKSHELL_DIR" ]]; then
            echo "[DRY-RUN] Save current hypr/quickshell dirs into $BACKUP_ROOT/<timestamp>-<id>"
        fi
        if [[ "$had_hypr" == "1" ]]; then
            echo "[DRY-RUN] Restore $latest/hypr -> $HYPR_DIR"
        else
            echo "[DRY-RUN] Leave $HYPR_DIR absent (did not exist prior to backup)"
        fi
        if [[ "$had_qs" == "1" ]]; then
            echo "[DRY-RUN] Restore $latest/quickshell -> $QUICKSHELL_DIR"
        else
            echo "[DRY-RUN] Leave $QUICKSHELL_DIR absent (did not exist prior to backup)"
        fi
    else
        stage_root="$(mktemp -d "$XDG_CONFIG_HOME/.marathon-stage.XXXXXXXX")"
        saved=''
        saved_hypr=0
        saved_qs=0
        restored_hypr=0
        restored_qs=0
        cleanup() {
            local status=$?
            trap - EXIT
            if [[ -n "$stage_root" && -d "$stage_root" && ! -L "$stage_root" ]]; then
                rm -rf -- "${stage_root:?}"
            fi
            if [[ "$status" -ne 0 ]]; then
                if [[ "$saved_hypr" -eq 1 ]]; then
                    if [[ "$restored_hypr" -eq 1 && -d "$HYPR_DIR" && ! -L "$HYPR_DIR" ]]; then
                        rm -rf -- "${HYPR_DIR:?}"
                    fi
                    if [[ ! -e "$HYPR_DIR" && -n "$saved" && -d "$saved/hypr" ]]; then
                        mv -- "$saved/hypr" "$HYPR_DIR"
                    fi
                fi
                if [[ "$saved_qs" -eq 1 ]]; then
                    if [[ "$restored_qs" -eq 1 && -d "$QUICKSHELL_DIR" && ! -L "$QUICKSHELL_DIR" ]]; then
                        rm -rf -- "${QUICKSHELL_DIR:?}"
                    fi
                    if [[ ! -e "$QUICKSHELL_DIR" && -n "$saved" && -d "$saved/quickshell" ]]; then
                        mv -- "$saved/quickshell" "$QUICKSHELL_DIR"
                    fi
                fi
            fi
            exit "$status"
        }
        trap cleanup EXIT
        trap 'exit 130' INT
        trap 'exit 143' TERM

        if [[ "$had_hypr" == "1" ]]; then
            cp -a -- "$latest/hypr" "$stage_root/hypr"
        fi
        if [[ "$had_qs" == "1" ]]; then
            cp -a -- "$latest/quickshell" "$stage_root/quickshell"
        fi

        if [[ -d "$HYPR_DIR" || -d "$QUICKSHELL_DIR" ]]; then
            mkdir -p "$BACKUP_ROOT"
            saved="$(mktemp -d "$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)-XXXXXXXX")"
            if [[ -d "$HYPR_DIR" ]]; then
                mv -- "$HYPR_DIR" "$saved/hypr"
                saved_hypr=1
            fi
            if [[ -d "$QUICKSHELL_DIR" ]]; then
                mv -- "$QUICKSHELL_DIR" "$saved/quickshell"
                saved_qs=1
            fi
            write_backup_manifest "$saved" "$saved_hypr" "$saved_qs"
            echo "[MARATHON] Current configs saved: $saved"
        fi

        if [[ "$had_hypr" == "1" ]]; then
            mv -- "$stage_root/hypr" "$HYPR_DIR"
            restored_hypr=1
        fi
        if [[ "$had_qs" == "1" ]]; then
            mv -- "$stage_root/quickshell" "$QUICKSHELL_DIR"
            restored_qs=1
        fi
        rm -rf -- "${stage_root:?}"
        stage_root=''
    fi
else
    if [[ -d "$HYPR_DIR" ]]; then
        run_or_dry rm -rf -- "${HYPR_DIR:?}"
    fi
    if [[ -d "$QUICKSHELL_DIR" ]]; then
        run_or_dry rm -rf -- "${QUICKSHELL_DIR:?}"
    fi
    if [[ -f "$LEGACY_LAUNCHER_BIN" && ! -L "$LEGACY_LAUNCHER_BIN" ]]; then
        run_or_dry rm -f -- "$LEGACY_LAUNCHER_BIN"
    fi
fi

echo "[MARATHON] Uninstall/rollback step finished cleanly."
