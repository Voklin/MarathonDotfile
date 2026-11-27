#!/usr/bin/env bash
# Shared path guards, dual-directory backup validation, and dependency installer.
set -euo pipefail

profile_paths() {
    : "${HOME:?HOME must be set}"
    XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
    [[ "$HOME" == /* && "$XDG_CONFIG_HOME" == /* ]] || {
        echo 'ERROR: HOME and XDG_CONFIG_HOME must be absolute paths.' >&2
        return 1
    }
    XDG_CONFIG_HOME="${XDG_CONFIG_HOME%/}"
    [[ -n "$XDG_CONFIG_HOME" && "$HOME" != / ]] || return 1
    HYPR_DIR="$XDG_CONFIG_HOME/hypr"
    QUICKSHELL_DIR="$XDG_CONFIG_HOME/quickshell"
    TARGET_DIR="$QUICKSHELL_DIR"
    BACKUP_ROOT="$XDG_CONFIG_HOME/marathon-tactical-backups"
    APP_BACKUP_ROOT="$XDG_CONFIG_HOME/marathon-tactical-app-backups"
    BIN_DIR="$HOME/.local/bin"
    LEGACY_LAUNCHER_BIN="$BIN_DIR/marathon-tactical-session"
    local path
    for path in "$HYPR_DIR" "$QUICKSHELL_DIR" "$BACKUP_ROOT" "$APP_BACKUP_ROOT"; do
        [[ ! -L "$path" && "$(readlink -m -- "$path")" == "$path" ]] || {
            printf 'ERROR: Refusing symlinked or non-normalized destination: %s\n' "$path" >&2
            return 1
        }
    done
    [[ ! -e "$HYPR_DIR" || -d "$HYPR_DIR" ]] || {
        echo 'ERROR: Hyprland config destination is not a directory.' >&2
        return 1
    }
    [[ ! -e "$QUICKSHELL_DIR" || -d "$QUICKSHELL_DIR" ]] || {
        echo 'ERROR: Quickshell config destination is not a directory.' >&2
        return 1
    }
}

write_backup_manifest() {
    local dir="$1"
    local had_hypr="$2"
    local had_quickshell="$3"
    cat > "$dir/manifest.txt" <<EOF
FORMAT=standard-dotfiles-v1
HAD_HYPR=${had_hypr}
HAD_QUICKSHELL=${had_quickshell}
EOF
    : > "$dir/.ready"
}

read_backup_manifest() {
    local dir="$1"
    [[ -d "$dir" && ! -L "$dir" ]] || return 1
    [[ -f "$dir/.ready" && ! -L "$dir/.ready" ]] || return 1
    [[ -f "$dir/manifest.txt" && ! -L "$dir/manifest.txt" ]] || return 1

    local format='' had_hypr='' had_qs='' key='' val=''
    while IFS='=' read -r key val; do
        [[ -n "$key" ]] || continue
        case "$key" in
            FORMAT) format="$val" ;;
            HAD_HYPR) had_hypr="$val" ;;
            HAD_QUICKSHELL) had_qs="$val" ;;
            *) return 1 ;;
        esac
    done < "$dir/manifest.txt"

    [[ "$format" == "standard-dotfiles-v1" ]] || return 1
    [[ "$had_hypr" == "0" || "$had_hypr" == "1" ]] || return 1
    [[ "$had_qs" == "0" || "$had_qs" == "1" ]] || return 1
    [[ "$had_hypr" == "1" || "$had_qs" == "1" ]] || return 1
    if [[ "$had_hypr" == "1" ]]; then
        [[ -d "$dir/hypr" && ! -L "$dir/hypr" ]] || return 1
    fi
    if [[ "$had_qs" == "1" ]]; then
        [[ -d "$dir/quickshell" && ! -L "$dir/quickshell" ]] || return 1
    fi
    printf '%s %s\n' "$had_hypr" "$had_qs"
}

latest_profile_backup() {
    local candidate latest=''
    [[ -d "$BACKUP_ROOT" ]] || return 1
    for candidate in "$BACKUP_ROOT"/*; do
        read_backup_manifest "$candidate" >/dev/null 2>&1 || continue
        if [[ -z "$latest" || "$candidate" -nt "$latest" ]]; then
            latest="$candidate"
        fi
    done
    [[ -n "$latest" ]] || return 1
    printf '%s\n' "$latest"
}

has_pending_app_backup() {
    local candidate
    [[ -d "$APP_BACKUP_ROOT" ]] || return 1
    for candidate in "$APP_BACKUP_ROOT"/*; do
        [[ -d "$candidate" && ! -L "$candidate" && -f "$candidate/.ready" && ! -e "$candidate/.restored" ]] || continue
        return 0
    done
    return 1
}

read_package_manifest() {
    local manifest="$1"
    [[ -f "$manifest" ]] || return 1
    grep -vE '^[[:space:]]*(#|$)' -- "$manifest" | awk '{print $1}'
}

package_installed() {
    local pkg="$1"
    if [[ "$pkg" == "quickshell" ]]; then
        pacman -Qi quickshell >/dev/null 2>&1 || pacman -Qi quickshell-git >/dev/null 2>&1 || command -v quickshell >/dev/null 2>&1
        return $?
    fi
    pacman -Qi -- "$pkg" >/dev/null 2>&1
}

install_missing_dependencies() {
    local manifest="$1"
    local dry_run="${2:-0}"
    if [[ ! -f "$manifest" ]]; then
        printf '[MARATHON] ERROR: Package manifest not found: %s\n' "$manifest" >&2
        return 1
    fi
    if ! command -v pacman >/dev/null 2>&1; then
        printf '[MARATHON] pacman not found in PATH; skipping automatic package installation.\n'
        return 0
    fi

    local pkg
    local -a missing_pkgs=()
    while IFS= read -r pkg; do
        [[ -n "$pkg" ]] || continue
        if ! package_installed "$pkg"; then
            missing_pkgs+=("$pkg")
        fi
    done < <(read_package_manifest "$manifest")

    if [[ "${#missing_pkgs[@]}" -eq 0 ]]; then
        printf '[MARATHON] All dependencies from %s are already installed.\n' "$manifest"
        return 0
    fi

    printf '[MARATHON] Missing dependencies (%d): %s\n' "${#missing_pkgs[@]}" "${missing_pkgs[*]}"

    local -a repo_pkgs=()
    local -a aur_pkgs=()
    for pkg in "${missing_pkgs[@]}"; do
        if pacman -Si -- "$pkg" >/dev/null 2>&1; then
            repo_pkgs+=("$pkg")
        else
            aur_pkgs+=("$pkg")
        fi
    done

    if [[ "${#repo_pkgs[@]}" -gt 0 ]]; then
        if [[ "$dry_run" -eq 1 ]]; then
            printf '[DRY-RUN] sudo pacman -S --needed --noconfirm -- %s\n' "${repo_pkgs[*]}"
        else
            printf '[MARATHON] Downloading and installing repository packages (%d)...\n' "${#repo_pkgs[@]}"
            sudo pacman -S --needed --noconfirm -- "${repo_pkgs[@]}"
        fi
    fi

    if [[ "${#aur_pkgs[@]}" -gt 0 ]]; then
        local aur_helper=""
        if command -v paru >/dev/null 2>&1; then
            aur_helper="paru"
        elif command -v yay >/dev/null 2>&1; then
            aur_helper="yay"
        fi

        if [[ -n "$aur_helper" ]]; then
            if [[ "$dry_run" -eq 1 ]]; then
                printf '[DRY-RUN] %s -S --needed --noconfirm -- %s\n' "$aur_helper" "${aur_pkgs[*]}"
            else
                printf '[MARATHON] Downloading and installing AUR packages via %s (%d)...\n' "$aur_helper" "${#aur_pkgs[@]}"
                "$aur_helper" -S --needed --noconfirm -- "${aur_pkgs[@]}"
            fi
        else
            printf '[MARATHON] WARNING: AUR helper (paru/yay) not found for packages: %s\n' "${aur_pkgs[*]}" >&2
        fi
    fi
}
