#!/usr/bin/env python3
"""Generate MARATHON Tactical Plymouth PNG assets from crisp geometric SVGs."""

import shutil
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
PLYMOUTH_DIR = REPO_ROOT / "system" / "plymouth" / "marathon-tactical"
LOCK_DIR = REPO_ROOT / "design" / "lock"

# Exact Tokens.qml TACTICAL RUNNER palette
BG_VOID = "#080B0A"
SURFACE = "#141C18"
SURFACE_PRESSED = "#0E1411"
SIGNAL = "#C9FF16"
SIGNAL_MUTED = "#8FB812"
BORDER = "#354D24"
BORDER_SUBTLE = "#223118"
BORDER_STRONG = "#4E7036"
GRID_MAIN = "#1B2A22"
TEXT = "#F0F4E8"
MUTED = "#99A89C"


def _brackets_svg(w: int, h: int, arm: int, color: str = SIGNAL) -> str:
    return (
        f'<rect x="0" y="0" width="{arm}" height="2" fill="{color}"/>'
        f'<rect x="0" y="0" width="2" height="{arm}" fill="{color}"/>'
        f'<rect x="{w - arm}" y="0" width="{arm}" height="2" fill="{color}"/>'
        f'<rect x="{w - 2}" y="0" width="2" height="{arm}" fill="{color}"/>'
        f'<rect x="0" y="{h - 2}" width="{arm}" height="2" fill="{color}"/>'
        f'<rect x="0" y="{h - arm}" width="2" height="{arm}" fill="{color}"/>'
        f'<rect x="{w - arm}" y="{h - 2}" width="{arm}" height="2" fill="{color}"/>'
        f'<rect x="{w - 2}" y="{h - arm}" width="2" height="{arm}" fill="{color}"/>'
    )


def _pixel_matrix_svg(right_x: int, top_y: int, band_h: int, color: str = BG_VOID) -> str:
    cell, gap, cols, rows = 4, 2, 6, 2
    matrix_h = rows * cell + gap
    start_y = top_y + (band_h - matrix_h) // 2
    total_w = cols * (cell + gap) - gap
    start_x = right_x - total_w
    parts = []
    for r in range(rows):
        for c in range(cols):
            if (r + c) % 2 == 0 or c in (cols - 1, cols - 2):
                parts.append(
                    f'<rect x="{start_x + c * (cell + gap)}" y="{start_y + r * (cell + gap)}" '
                    f'width="{cell}" height="{cell}" fill="{color}"/>'
                )
    return "".join(parts)


def build_emblem_svg() -> str:
    s = 240
    band_h = 24
    bay_x, bay_y, bay_w, bay_h = 18, 42, s - 36, s - 60
    cx, cy = bay_x + bay_w // 2, bay_y + bay_h // 2
    arm_w, outer_r, inner_cut = 24, 56, 16
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="{s}" height="{s}" viewBox="0 0 {s} {s}" shape-rendering="crispEdges">
  <rect x="0" y="0" width="{s}" height="{s}" fill="{SURFACE}"/>
  <rect x="0.5" y="0.5" width="{s - 1}" height="{s - 1}" fill="none" stroke="{BORDER}" stroke-width="1"/>
  <rect x="1" y="1" width="{s - 2}" height="{band_h}" fill="{SIGNAL}"/>
  <rect x="1" y="{1 + band_h}" width="{s - 2}" height="1" fill="{BORDER_STRONG}"/>
  <text x="10" y="17" fill="{BG_VOID}" font-family="JetBrains Mono, monospace" font-size="11" font-weight="700" letter-spacing="1">+ SECTOR // U73 +</text>
  {_pixel_matrix_svg(s - 10, 1, band_h)}
  <rect x="{bay_x}" y="{bay_y}" width="{bay_w}" height="{bay_h}" fill="{SURFACE_PRESSED}"/>
  <rect x="{bay_x + 0.5}" y="{bay_y + 0.5}" width="{bay_w - 1}" height="{bay_h - 1}" fill="none" stroke="{BORDER_SUBTLE}" stroke-width="1"/>
  <line x1="{cx}" y1="{bay_y + 10}" x2="{cx}" y2="{bay_y + bay_h - 10}" stroke="{GRID_MAIN}" stroke-width="1"/>
  <line x1="{bay_x + 10}" y1="{cy}" x2="{bay_x + bay_w - 10}" y2="{cy}" stroke="{GRID_MAIN}" stroke-width="1"/>
  <rect x="{cx - arm_w // 2}" y="{cy - outer_r}" width="{arm_w}" height="{outer_r * 2}" fill="{SIGNAL}"/>
  <rect x="{cx - outer_r}" y="{cy - arm_w // 2}" width="{outer_r * 2}" height="{arm_w}" fill="{SIGNAL}"/>
  <rect x="{cx - inner_cut}" y="{cy - inner_cut}" width="{inner_cut * 2}" height="{inner_cut * 2}" fill="{SURFACE_PRESSED}"/>
  <rect x="{cx - inner_cut + 0.5}" y="{cy - inner_cut + 0.5}" width="{inner_cut * 2 - 1}" height="{inner_cut * 2 - 1}" fill="none" stroke="{BORDER_STRONG}" stroke-width="1"/>
  <rect x="{cx - 5}" y="{cy - 5}" width="10" height="10" fill="{SIGNAL}"/>
  <rect x="{bay_x + 8}" y="{bay_y + 8}" width="6" height="2" fill="{SIGNAL}"/>
  <rect x="{bay_x + bay_w - 14}" y="{bay_y + bay_h - 10}" width="6" height="2" fill="{BORDER_STRONG}"/>
  {_brackets_svg(s, s, 12)}
</svg>
"""


def build_seg_on_svg() -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="12" viewBox="0 0 20 12" shape-rendering="crispEdges">'
        f'<rect x="0" y="0" width="20" height="12" fill="{SIGNAL}"/>'
        f'<rect x="0" y="11" width="20" height="1" fill="{SIGNAL_MUTED}"/>'
        "</svg>\n"
    )


def build_seg_off_svg() -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="12" viewBox="0 0 20 12" shape-rendering="crispEdges">'
        f'<rect x="0" y="0" width="20" height="12" fill="{SURFACE_PRESSED}"/>'
        f'<rect x="0.5" y="0.5" width="19" height="11" fill="none" stroke="{BORDER}" stroke-width="1"/>'
        "</svg>\n"
    )


def build_luks_panel_svg() -> str:
    w, h, band_h = 480, 168, 24
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" shape-rendering="crispEdges">
  <rect x="0" y="0" width="{w}" height="{h}" fill="{SURFACE}"/>
  <rect x="0.5" y="0.5" width="{w - 1}" height="{h - 1}" fill="none" stroke="{BORDER}" stroke-width="1"/>
  <rect x="1" y="1" width="{w - 2}" height="{band_h}" fill="{SIGNAL}"/>
  <rect x="1" y="{1 + band_h}" width="{w - 2}" height="1" fill="{BORDER_STRONG}"/>
  <text x="12" y="17" fill="{BG_VOID}" font-family="JetBrains Mono, monospace" font-size="11" font-weight="700" letter-spacing="1">+ AUTHENTICATION // STORAGE UNLOCK +</text>
  {_pixel_matrix_svg(w - 12, 1, band_h)}
  <rect x="20" y="88" width="{w - 40}" height="40" fill="{SURFACE_PRESSED}"/>
  <rect x="20.5" y="88.5" width="{w - 41}" height="39" fill="none" stroke="{BORDER_STRONG}" stroke-width="1"/>
  <rect x="21" y="89" width="3" height="38" fill="{SIGNAL}"/>
  <text x="20" y="149" fill="{MUTED}" font-family="JetBrains Mono, monospace" font-size="10" letter-spacing="0.8">ENTER LUKS PASSPHRASE TO DECRYPT VOLUME</text>
  {_brackets_svg(w, h, 10)}
</svg>
"""


def build_lock_badge_svg() -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 20 20" '
        f'fill="none" stroke="{SIGNAL}" stroke-width="1.6" stroke-linecap="square" stroke-linejoin="miter">'
        '<rect x="4" y="9" width="12" height="8"/>'
        '<polyline points="7,9 7,5 10,3 13,5 13,9"/>'
        f'<rect x="9.2" y="12" width="1.6" height="2.4" fill="{SIGNAL}" stroke="none"/>'
        "</svg>\n"
    )


def build_bullet_svg() -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="9" height="9" viewBox="0 0 9 9" shape-rendering="crispEdges">'
        f'<rect x="0" y="0" width="9" height="9" fill="{SIGNAL}"/>'
        "</svg>\n"
    )


def build_bar_bg_svg() -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="4" height="36" viewBox="0 0 4 36" shape-rendering="crispEdges">'
        f'<rect x="0" y="0" width="4" height="36" fill="{SURFACE}"/>'
        f'<rect x="0" y="0" width="4" height="1" fill="{BORDER}"/>'
        f'<rect x="0" y="35" width="4" height="1" fill="{BORDER}"/>'
        "</svg>\n"
    )


def build_bar_accent_svg() -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="6" height="36" viewBox="0 0 6 36" shape-rendering="crispEdges">'
        f'<rect x="0" y="0" width="6" height="36" fill="{SIGNAL}"/>'
        "</svg>\n"
    )


def build_checker_decal_svg() -> str:
    cells, cw, ch, gap = 18, 7, 5, 1
    w = cells * (cw + gap)
    rects = []
    for i in range(cells):
        y = 0 if (i % 2 == 0) else (ch + gap)
        color = SIGNAL if i < 12 else BORDER_STRONG
        rects.append(f'<rect x="{i * (cw + gap)}" y="{y}" width="{cw}" height="{ch}" fill="{color}"/>')
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="11" viewBox="0 0 {w} 11" shape-rendering="crispEdges">'
        f'{"".join(rects)}'
        "</svg>\n"
    )


def build_reticle_svg() -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="15" height="15" viewBox="0 0 15 15" shape-rendering="crispEdges">'
        f'<rect x="2" y="7" width="11" height="1" fill="{GRID_MAIN}"/>'
        f'<rect x="7" y="2" width="1" height="11" fill="{GRID_MAIN}"/>'
        "</svg>\n"
    )


def _rasterize_svg(svg_text: str, out_png: Path, rsvg_bin: str | None, magick_bin: str | None) -> None:
    out_png.parent.mkdir(parents=True, exist_ok=True)
    if rsvg_bin:
        res = subprocess.run(
            [rsvg_bin, "--output", str(out_png), "-"],
            input=svg_text.encode("utf-8"),
            capture_output=True,
        )
        if res.returncode != 0:
            raise RuntimeError(f"rsvg-convert failed for {out_png}: {res.stderr.decode('utf-8', errors='replace')}")
        return

    if magick_bin:
        res = subprocess.run(
            [magick_bin, "-background", "none", "svg:-", f"png:{out_png}"],
            input=svg_text.encode("utf-8"),
            capture_output=True,
        )
        if res.returncode != 0:
            raise RuntimeError(f"magick failed for {out_png}: {res.stderr.decode('utf-8', errors='replace')}")
        return

    try:
        from PySide6.QtCore import QByteArray
        from PySide6.QtGui import QGuiApplication, QImage, QPainter
        from PySide6.QtSvg import QSvgRenderer
    except ImportError as exc:
        raise RuntimeError("Need rsvg-convert, ImageMagick, or PySide6 to generate Plymouth PNG sprites") from exc

    if QGuiApplication.instance() is None:
        QGuiApplication(sys.argv)
    renderer = QSvgRenderer(QByteArray(svg_text.encode("utf-8")))
    sz = renderer.defaultSize()
    img = QImage(sz.width(), sz.height(), QImage.Format.Format_ARGB32)
    img.fill(0)
    painter = QPainter(img)
    renderer.render(painter)
    painter.end()
    if not img.save(str(out_png), "PNG"):
        raise RuntimeError(f"Failed to save {out_png}")


def main() -> int:
    rsvg_bin = shutil.which("rsvg-convert")
    magick_bin = shutil.which("magick")
    specs = {
        "emblem.png": build_emblem_svg(),
        "seg_on.png": build_seg_on_svg(),
        "seg_off.png": build_seg_off_svg(),
        "panel_bg.png": build_luks_panel_svg(),
        "lock_badge.png": build_lock_badge_svg(),
        "bullet.png": build_bullet_svg(),
        "bar_bg.png": build_bar_bg_svg(),
        "bar_accent.png": build_bar_accent_svg(),
        "checker_decal.png": build_checker_decal_svg(),
        "reticle.png": build_reticle_svg(),
    }
    for name, svg in specs.items():
        _rasterize_svg(svg, PLYMOUTH_DIR / name, rsvg_bin, magick_bin)
    lock_specs = {
        "u73-emblem.png": build_emblem_svg(),
        "checker-decal.png": build_checker_decal_svg(),
    }
    for name, svg in lock_specs.items():
        _rasterize_svg(svg, LOCK_DIR / name, rsvg_bin, magick_bin)
    print(f"Generated {len(specs)} Plymouth PNGs and {len(lock_specs)} Lock PNGs")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
