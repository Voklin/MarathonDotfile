#!/usr/bin/env bash
# MARATHON Tactical — Sysfs Thermal Sensor Enumerator (<path>|<name>)

set -euo pipefail

SYS_CLASS_ROOT="${MARATHON_SYS_CLASS_ROOT:-/sys/class}"

if [[ -d "$SYS_CLASS_ROOT/hwmon" ]]; then
    for dir in "$SYS_CLASS_ROOT/hwmon"/hwmon*; do
        [[ -d "$dir" ]] || continue
        [[ -r "$dir/name" ]] || continue
        name="$(tr -d '\r\n' < "$dir/name" 2>/dev/null || true)"
        [[ -n "$name" ]] || continue
        for inp in "$dir"/temp*_input; do
            [[ -r "$inp" ]] || continue
            printf '%s|%s\n' "$inp" "$name"
            break
        done
    done
fi

if [[ -d "$SYS_CLASS_ROOT/thermal" ]]; then
    for dir in "$SYS_CLASS_ROOT/thermal"/thermal_zone*; do
        [[ -d "$dir" ]] || continue
        [[ -r "$dir/type" && -r "$dir/temp" ]] || continue
        tz_type="$(tr -d '\r\n' < "$dir/type" 2>/dev/null || true)"
        [[ -n "$tz_type" ]] || continue
        printf '%s|%s\n' "$dir/temp" "$tz_type"
    done
fi
