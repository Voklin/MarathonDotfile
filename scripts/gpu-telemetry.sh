#!/usr/bin/env bash
set -euo pipefail

json_escape() {
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'\n'/ }"
    s="${s//$'\r'/}"
    printf '%s' "$s"
}

entries=()
has_nvidia=0

if command -v nvidia-smi >/dev/null 2>&1; then
    while IFS=',' read -r idx name util mem_used mem_tot temp; do
        idx="$(printf '%s' "$idx" | xargs)"
        [ -n "$idx" ] || continue
        name="$(printf '%s' "$name" | xargs)"
        util="$(printf '%s' "$util" | xargs)"
        mem_used="$(printf '%s' "$mem_used" | xargs)"
        mem_tot="$(printf '%s' "$mem_tot" | xargs)"
        temp="$(printf '%s' "$temp" | xargs)"
        [[ "$util" =~ ^[0-9]+([.][0-9]+)?$ ]] || util="0"
        [[ "$mem_used" =~ ^[0-9]+([.][0-9]+)?$ ]] || mem_used="0"
        [[ "$mem_tot" =~ ^[0-9]+([.][0-9]+)?$ ]] || mem_tot="0"
        [[ "$temp" =~ ^[0-9]+([.][0-9]+)?$ ]] || temp="0"
        util_int="${util%%.*}"
        mem_used_int="${mem_used%%.*}"
        mem_tot_int="${mem_tot%%.*}"
        temp_int="${temp%%.*}"
        entries+=("{\"id\":\"nvidia-${idx}\",\"name\":\"$(json_escape "${name:-NVIDIA GPU}")\",\"vendor\":\"NVIDIA\",\"usagePct\":${util_int:-0},\"vramUsedMb\":${mem_used_int:-0},\"vramTotalMb\":${mem_tot_int:-0},\"tempC\":${temp_int:-0}}")
        has_nvidia=1
    done < <(timeout 2 nvidia-smi --query-gpu=index,name,utilization.gpu,memory.used,memory.total,temperature.gpu --format=csv,noheader,nounits 2>/dev/null || true)
fi

for card in /sys/class/drm/card[0-9]*; do
    [ -e "$card/device/vendor" ] || continue
    case "$(basename "$card")" in
        *-*) continue ;;
    esac
    vendor_hex="$(tr -d '[:space:]' < "$card/device/vendor" 2>/dev/null || true)"
    if [ "$vendor_hex" = "0x10de" ] && [ "$has_nvidia" -eq 1 ]; then
        continue
    fi
    vendor_name="GPU"
    case "$vendor_hex" in
        0x1002) vendor_name="AMD" ;;
        0x8086) vendor_name="INTEL" ;;
        0x10de) vendor_name="NVIDIA" ;;
    esac

    busy=0
    if [ -r "$card/device/gpu_busy_percent" ]; then
        raw_busy="$(tr -d '[:space:]' < "$card/device/gpu_busy_percent" 2>/dev/null || echo 0)"
        [[ "$raw_busy" =~ ^[0-9]+$ ]] && busy="$raw_busy"
    fi

    vram_used_mb=0
    vram_tot_mb=0
    if [ -r "$card/device/mem_info_vram_used" ]; then
        raw_u="$(tr -d '[:space:]' < "$card/device/mem_info_vram_used" 2>/dev/null || echo 0)"
        [[ "$raw_u" =~ ^[0-9]+$ ]] && vram_used_mb=$((raw_u / 1048576))
    fi
    if [ -r "$card/device/mem_info_vram_total" ]; then
        raw_t="$(tr -d '[:space:]' < "$card/device/mem_info_vram_total" 2>/dev/null || echo 0)"
        [[ "$raw_t" =~ ^[0-9]+$ ]] && vram_tot_mb=$((raw_t / 1048576))
    fi

    temp_c=0
    for tfile in "$card"/device/hwmon/hwmon*/temp1_input; do
        [ -r "$tfile" ] || continue
        raw_temp="$(tr -d '[:space:]' < "$tfile" 2>/dev/null || echo 0)"
        if [[ "$raw_temp" =~ ^[0-9]+$ ]] && [ "$raw_temp" -gt 0 ]; then
            if [ "$raw_temp" -gt 1000 ]; then
                temp_c=$((raw_temp / 1000))
            else
                temp_c="$raw_temp"
            fi
            break
        fi
    done

    card_name="${vendor_name} Graphics"
    if [ -r "$card/device/uevent" ] && command -v lspci >/dev/null 2>&1; then
        pci_slot="$(awk -F= '/^PCI_SLOT_NAME=/{print $2; exit}' "$card/device/uevent" 2>/dev/null || true)"
        if [ -n "$pci_slot" ]; then
            pci_desc="$(lspci -s "$pci_slot" 2>/dev/null | sed -E 's/^[^ ]+ [^:]+: //; s/ \(rev [^)]+\)$//' | sed -E 's/Advanced Micro Devices, Inc\. \[AMD\/ATI\] /AMD /; s/NVIDIA Corporation /NVIDIA /; s/Intel Corporation /Intel /')"
            [ -n "$pci_desc" ] && card_name="$pci_desc"
        fi
    fi

    card_id="drm-$(basename "$card")"
    entries+=("{\"id\":\"${card_id}\",\"name\":\"$(json_escape "$card_name")\",\"vendor\":\"${vendor_name}\",\"usagePct\":${busy},\"vramUsedMb\":${vram_used_mb},\"vramTotalMb\":${vram_tot_mb},\"tempC\":${temp_c}}")
done

printf '['
for ((i = 0; i < ${#entries[@]}; i++)); do
    [ "$i" -gt 0 ] && printf ','
    printf '%s' "${entries[$i]}"
done
printf ']\n'
