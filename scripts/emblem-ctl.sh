#!/usr/bin/env bash
# MARATHON Tactical — Custom Emblem Picker & Hyprlock Asset Synchronizer

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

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

    local xdg_pics=""
    if command -v xdg-user-dir >/dev/null 2>&1; then
        xdg_pics="$(xdg-user-dir PICTURES 2>/dev/null || true)"
    fi

    local d
    for d in \
        "$xdg_pics" \
        "$HOME/Pictures" \
        "$HOME/Изображения" \
        "$HOME/Downloads" \
        "$HOME/Загрузки" \
        "$REPO_ROOT/design/lock" \
        "${HOME:-/}"
    do
        if [[ -n "$d" && -d "$d" ]]; then
            printf '%s\n' "$d"
            return 0
        fi
    done
    printf '/\n'
}

cmd_pick() {
    local kind="$1"
    local hint="${2:-}"
    local start_dir
    start_dir="$(default_start_dir "$hint")"

    local title="MARATHON // SELECT EMBLEM ICON"
    if [[ "$kind" == "banner" ]]; then
        title="MARATHON // SELECT EMBLEM BANNER"
    fi

    local selected=""
    local rc=0
    if [[ -n "${MARATHON_KDIALOG_BIN:-}" ]] || command -v kdialog >/dev/null 2>&1; then
        local bin="${MARATHON_KDIALOG_BIN:-kdialog}"
        selected="$("$bin" --title "$title" --getopenfilename "$start_dir" "Images (*.png *.jpg *.jpeg *.webp *.bmp *.svg)" </dev/null)" || rc=$?
    elif [[ -n "${MARATHON_ZENITY_BIN:-}" ]] || command -v zenity >/dev/null 2>&1; then
        local bin="${MARATHON_ZENITY_BIN:-zenity}"
        selected="$("$bin" --file-selection --title="$title" --filename="$start_dir/" --file-filter="Images | *.png *.jpg *.jpeg *.webp *.bmp *.svg" </dev/null)" || rc=$?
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

cmd_prepare_lock() {
    if [[ $# -lt 8 ]]; then
        echo "Usage: emblem-ctl.sh prepare-lock <out_icon_png> <preset_id> <custom_icon_path> <accent_hex> <bg_hex> <surface_hex> <text_hex> <muted_hex> [<out_banner_png> <custom_banner_path>]" >&2
        exit 2
    fi

    python3 - "$@" <<'PYEOF'
import math
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageOps

out_icon = Path(sys.argv[1])
preset_id = (sys.argv[2] or "U73_CRUCIFORM").strip().upper()
custom_icon = (sys.argv[3] or "").strip()
accent_hex = (sys.argv[4] or "#C9FF16").strip()
bg_hex = (sys.argv[5] or "#080B0A").strip()
surface_hex = (sys.argv[6] or "#141C18").strip()
text_hex = (sys.argv[7] or "#F0F4E8").strip()
muted_hex = (sys.argv[8] or "#99A89C").strip()
out_banner = Path(sys.argv[9]) if len(sys.argv) > 9 and sys.argv[9].strip() else None
custom_banner = (sys.argv[10] or "").strip() if len(sys.argv) > 10 else ""


def hex_rgba(h: str, alpha: int = 255):
    s = h.lstrip("#")
    if len(s) != 6:
        s = "C9FF16"
    try:
        r = int(s[0:2], 16)
        g = int(s[2:4], 16)
        b = int(s[4:6], 16)
        return (r, g, b, alpha)
    except ValueError:
        return (201, 255, 22, alpha)


def load_raster_or_svg(src_path: str, max_w: int, max_h: int):
    if not src_path:
        return None
    p = Path(src_path)
    if not p.is_file():
        return None
    suffix = p.suffix.lower()
    if suffix == ".svg":
        rsvg = shutil.which("rsvg-convert")
        if rsvg:
            with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
                tmp_png = Path(tf.name)
            try:
                res = subprocess.run(
                    [rsvg, "-w", str(max_w), "-h", str(max_h), "--keep-aspect-ratio", "-o", str(tmp_png), str(p)],
                    stdin=subprocess.DEVNULL,
                    capture_output=True,
                    timeout=10,
                )
                if res.returncode == 0 and tmp_png.is_file():
                    with Image.open(tmp_png) as im:
                        return im.convert("RGBA")
            except Exception:
                return None
            finally:
                tmp_png.unlink(missing_ok=True)
        return None
    try:
        with Image.open(p) as im:
            im = ImageOps.exif_transpose(im)
            return im.convert("RGBA")
    except Exception:
        return None


def draw_preset_icon(size: int, preset: str) -> Image.Image:
    legacy = {
        "S50_BOWTIE": "SKULL_PROMPT",
        "M03_HEXCORE": "APB_FREQUENCY",
        "N35_CHECKER": "CODED_INDEX",
        "TRAXUS_ORBIT": "CONFLUX_RADAR",
        "ONI_SIGNAL": "MIDA_CHEVRON",
    }
    p = legacy.get(preset, preset)
    motif_map = {
        "U73_CRUCIFORM": "cruciform",
        "SKULL_PROMPT": "skull",
        "APB_FREQUENCY": "frequency",
        "CODED_INDEX": "barcode",
        "CONFLUX_RADAR": "radar",
        "MIDA_CHEVRON": "mida",
    }
    motif = motif_map.get(p, "cruciform")

    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = size * 0.5
    cy = size * 0.5
    r = size * 0.42
    sig = hex_rgba(accent_hex)
    bg = hex_rgba(surface_hex)
    mut = hex_rgba(muted_hex)
    txt = hex_rgba(text_hex)

    if motif == "cruciform":
        arm = r * 0.36
        span = r * 1.65
        d.rectangle([cx - arm * 0.5, cy - span * 0.5, cx + arm * 0.5, cy + span * 0.5], fill=sig)
        d.rectangle([cx - span * 0.5, cy - arm * 0.5, cx + span * 0.5, cy + arm * 0.5], fill=sig)
        cut = arm * 1.35
        d.rectangle([cx - cut * 0.5, cy - cut * 0.5, cx + cut * 0.5, cy + cut * 0.5], fill=bg)
        core = arm * 0.65
        d.rectangle([cx - core * 0.5, cy - core * 0.5, cx + core * 0.5, cy + core * 0.5], fill=sig)
    elif motif == "skull":
        u = r / 5.0
        d.ellipse([cx - r * 0.96, cy - r * 0.96, cx + r * 0.96, cy + r * 0.96], outline=mut, width=max(4, int(size * 0.02)))
        d.rectangle([cx - 3.2 * u, cy - 3.0 * u, cx + 3.2 * u, cy + 0.8 * u], fill=txt)
        d.rectangle([cx - 2.4 * u, cy - 3.8 * u, cx + 2.4 * u, cy - 2.9 * u], fill=txt)
        d.rectangle([cx - 2.0 * u, cy + 0.8 * u, cx + 2.0 * u, cy + 3.0 * u], fill=txt)
        ex = 1.45 * u
        ey = -0.95 * u
        es = 0.78 * u
        w = max(5, int(u * 0.72))
        d.line([cx - ex - es, cy + ey - es, cx - ex + es, cy + ey + es], fill=bg, width=w)
        d.line([cx - ex + es, cy + ey - es, cx - ex - es, cy + ey + es], fill=bg, width=w)
        d.line([cx + ex - es, cy + ey - es, cx + ex + es, cy + ey + es], fill=bg, width=w)
        d.line([cx + ex + es, cy + ey - es, cx + ex - es, cy + ey + es], fill=bg, width=w)
        for t in (-1, 0, 1):
            d.rectangle([cx + t * 1.15 * u - 0.32 * u, cy + 1.8 * u, cx + t * 1.15 * u + 0.32 * u, cy + 2.95 * u], fill=sig)
    elif motif == "frequency":
        lw = max(8, int(size * 0.032))
        d.rectangle([cx - r * 0.78, cy - r * 0.78, cx + r * 0.78, cy + r * 0.78], outline=sig, width=lw)
        d.rectangle([cx - r * 0.48, cy - r * 0.48, cx + r * 0.48, cy + r * 0.48], outline=txt, width=lw)
        d.rectangle([cx - r * 0.2, cy - r * 0.2, cx + r * 0.2, cy + r * 0.2], fill=sig)
        d.rectangle([cx - r * 0.85, cy - r * 0.14, cx - r * 0.50, cy + r * 0.14], fill=bg)
        d.rectangle([cx + r * 0.50, cy - r * 0.14, cx + r * 0.85, cy + r * 0.14], fill=bg)
    elif motif == "barcode":
        bars = [
            (-0.78, 0.18, 1.50, False),
            (-0.46, 0.10, 1.50, True),
            (-0.22, 0.26, 1.50, False),
            (0.18, 0.14, 1.10, True),
            (0.46, 0.28, 1.50, False),
        ]
        for bx, bw, bh, is_acc in bars:
            d.rectangle(
                [cx + bx * r, cy - (bh * 0.5) * r, cx + (bx + bw) * r, cy + (bh * 0.5) * r],
                fill=sig if is_acc else txt,
            )
    elif motif == "radar":
        d.ellipse([cx - r * 0.84, cy - r * 0.84, cx + r * 0.84, cy + r * 0.84], outline=mut, width=max(5, int(size * 0.02)))
        d.arc([cx - r * 0.52, cy - r * 0.52, cx + r * 0.52, cy + r * 0.52], start=-135, end=45, fill=sig, width=max(8, int(size * 0.032)))
        lw_cross = max(4, int(size * 0.018))
        d.line([cx - r * 0.92, cy, cx + r * 0.92, cy], fill=txt, width=lw_cross)
        d.line([cx, cy - r * 0.92, cx, cy + r * 0.92], fill=txt, width=lw_cross)
        d.rectangle([cx - r * 0.16, cy - r * 0.16, cx + r * 0.16, cy + r * 0.16], fill=sig)
    else:
        dd = r * 0.84
        inner = r * 0.22
        for dx, dy in ((0, -1), (1, 0), (0, 1), (-1, 0)):
            px, py = -dy, dx
            pts = [
                (cx + dx * inner, cy + dy * inner),
                (cx + dx * dd + px * dd * 0.42, cy + dy * dd + py * dd * 0.42),
                (cx + dx * (dd * 0.68), cy + dy * (dd * 0.68)),
                (cx + dx * dd - px * dd * 0.42, cy + dy * dd - py * dd * 0.42),
            ]
            d.polygon(pts, fill=sig)
        d.rectangle([cx - r * 0.14, cy - r * 0.14, cx + r * 0.14, cy + r * 0.14], fill=txt)
    return img


def atomic_write_png(target: Path, img: Image.Image) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    tmp = target.parent / f".tmp.{target.name}.{os.getpid()}.png"
    img.save(tmp, format="PNG")
    os.replace(tmp, target)


# 1. Prepare 400x400 lock emblem icon
icon_canvas = Image.new("RGBA", (400, 400), (0, 0, 0, 0))
loaded_icon = load_raster_or_svg(custom_icon, 368, 368)
if loaded_icon is not None:
    loaded_icon.thumbnail((368, 368), Image.Resampling.LANCZOS)
    ox = (400 - loaded_icon.width) // 2
    oy = (400 - loaded_icon.height) // 2
    icon_canvas.alpha_composite(loaded_icon, (ox, oy))
else:
    icon_canvas = draw_preset_icon(400, preset_id)
atomic_write_png(out_icon, icon_canvas)

# 2. Prepare 616x128 (renders at 308x64 with hyprlock size=64) lock banner
if out_banner is not None:
    bw, bh = 616, 128
    loaded_banner = load_raster_or_svg(custom_banner, bw, bh)
    if loaded_banner is not None:
        fitted = ImageOps.fit(loaded_banner, (bw, bh), method=Image.Resampling.LANCZOS)
        # Apply vertical tactical surface scrim so WORKSTATION LOCKED text stays crisp
        scrim = Image.new("RGBA", (bw, bh), hex_rgba(surface_hex, 132))
        out_b = Image.alpha_composite(fitted, scrim)
        draw_b = ImageDraw.Draw(out_b)
        draw_b.rectangle([0, bh - 2, bw, bh], fill=hex_rgba(accent_hex, 140))
        atomic_write_png(out_banner, out_b)
    else:
        atomic_write_png(out_banner, Image.new("RGBA", (bw, bh), (0, 0, 0, 0)))
PYEOF
}

if [[ $# -lt 1 || -z "${1:-}" ]]; then
    echo "Usage: emblem-ctl.sh <pick-icon|pick-banner|prepare-lock> ..." >&2
    exit 2
fi

case "$1" in
    pick-icon)
        cmd_pick icon "${2:-}"
        ;;
    pick-banner)
        cmd_pick banner "${2:-}"
        ;;
    prepare-lock)
        shift
        cmd_prepare_lock "$@"
        ;;
    *)
        echo "Unknown subcommand: $1" >&2
        exit 2
        ;;
esac
