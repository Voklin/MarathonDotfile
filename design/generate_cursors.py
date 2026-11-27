#!/usr/bin/env python3
"""Build GeometricLime XCursor + Hyprcursor assets from self-contained 256x256 SVGs.

Sources:
  - `design/cursors/sources/GeometricLime/frame-layout.json`
  - `design/cursors/sources/GeometricLime/*.svg`
  - `design/cursors/sources/GeometricLime/frames/frame-01.svg` .. `frame-12.svg`
  - `design/cursors/sources/GeometricLime/wait-frames/wait-01.svg` .. `wait-12.svg`

Outputs `design/cursors/GeometricLime/` containing:
  - `cursors/`     multi-size (24, 32, 48, 64, 96) binary XCursor files + standard & MD5 symlinks
  - `hyprcursors/` native SVG .hlc archives compiled by `hyprcursor-util`
  - `index.theme`, `cursor.theme`, `manifest.hl`
"""

from __future__ import annotations

import hashlib
import json
import os
import shutil
import struct
import subprocess
import tempfile
from pathlib import Path
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parent.parent
SRC_ROOT = REPO_ROOT / "design" / "cursors" / "sources" / "GeometricLime"
OUT_ROOT = REPO_ROOT / "design" / "cursors" / "GeometricLime"

THEME_NAME = "GeometricLime"
SIZES = (24, 32, 48, 64, 96)


def load_layout() -> dict:
    layout_path = SRC_ROOT / "frame-layout.json"
    return json.loads(layout_path.read_text(encoding="utf-8"))


def build_cursor_specs(layout: dict) -> list[tuple[str, tuple[float, float], list[Path], int, list[str]]]:
    ptr_hot = (float(layout["pointerHotspot"][0]), float(layout["pointerHotspot"][1]))
    canvas_w = float(layout["frameSize"][0])
    delay_ms = int(layout["frameDurationMs"])
    frame_count = int(layout["frameCount"])

    progress_frames = [SRC_ROOT / "frames" / f"frame-{i:02d}.svg" for i in range(1, frame_count + 1)]
    wait_frames = [SRC_ROOT / "wait-frames" / f"wait-{i:02d}.svg" for i in range(1, frame_count + 1)]

    # (shape_name, (hx_256, hy_256), svg_paths, delay_ms, aliases_and_legacy_hashes)
    return [
        ("default", ptr_hot, [SRC_ROOT / "default.svg"], 0, [
            "arrow", "left_ptr", "top_left_arrow", "X_cursor",
        ]),
        ("right_ptr", (canvas_w - ptr_hot[0], ptr_hot[1]), [SRC_ROOT / "right_ptr.svg"], 0, []),
        ("center_ptr", (128.0, 44.0), [SRC_ROOT / "center_ptr.svg"], 0, []),
        ("pointer", (102.0, 48.0), [SRC_ROOT / "pointer.svg"], 0, [
            "hand", "hand1", "hand2", "pointing_hand",
            "9d800788f1b08800ae810202380a0822",
            "e29285e634086352946a0e7090d73106",
        ]),
        ("text", (128.0, 128.0), [SRC_ROOT / "text.svg"], 0, [
            "xterm", "ibeam", "208530c400c041818281048008011002",
        ]),
        ("vertical-text", (128.0, 128.0), [SRC_ROOT / "vertical-text.svg"], 0, []),
        ("crosshair", (128.0, 128.0), [SRC_ROOT / "crosshair.svg"], 0, [
            "cross", "tcross",
        ]),
        ("cell", (128.0, 128.0), [SRC_ROOT / "cell.svg"], 0, [
            "plus",
        ]),
        ("move", (128.0, 128.0), [SRC_ROOT / "move.svg"], 0, [
            "all-scroll", "fleur", "size_all",
            "4498f0e0c1937ffe01fd06f973665830",
            "9081237383d90e509aa00f00170e968f",
        ]),
        ("grab", (128.0, 128.0), [SRC_ROOT / "grab.svg"], 0, [
            "openhand",
        ]),
        ("grabbing", (128.0, 128.0), [SRC_ROOT / "grabbing.svg"], 0, [
            "closedhand", "dnd-move",
        ]),
        ("ew-resize", (128.0, 128.0), [SRC_ROOT / "ew-resize.svg"], 0, [
            "h_double_arrow", "sb_h_double_arrow", "size_hor", "size-hor", "split_h",
            "e-resize", "w-resize", "left_side", "right_side",
            "028006030e0e7ebffc7f7070c0600140",
            "14fef782d02440884392942c11205230",
        ]),
        ("ns-resize", (128.0, 128.0), [SRC_ROOT / "ns-resize.svg"], 0, [
            "v_double_arrow", "sb_v_double_arrow", "size_ver", "size-ver", "split_v",
            "n-resize", "s-resize", "top_side", "bottom_side",
            "00008160000006810000408080010102",
            "2870a09082c103050810ffdffffe0204",
        ]),
        ("nwse-resize", (128.0, 128.0), [SRC_ROOT / "nwse-resize.svg"], 0, [
            "size_fdiag", "size-fdiag", "nw-resize", "se-resize",
            "top_left_corner", "bottom_right_corner", "bd_double_arrow",
            "c7088f0f3e6c8088236ef8e1e3e70000",
        ]),
        ("nesw-resize", (128.0, 128.0), [SRC_ROOT / "nesw-resize.svg"], 0, [
            "size_bdiag", "size-bdiag", "ne-resize", "sw-resize",
            "top_right_corner", "bottom_left_corner", "fd_double_arrow",
            "fcf1c3c7cd4491d801f1e1c78f100000",
        ]),
        ("col-resize", (128.0, 128.0), [SRC_ROOT / "col-resize.svg"], 0, []),
        ("row-resize", (128.0, 128.0), [SRC_ROOT / "row-resize.svg"], 0, []),
        ("not-allowed", (128.0, 128.0), [SRC_ROOT / "not-allowed.svg"], 0, [
            "forbidden", "no-drop", "dnd-no-drop", "dnd-none",
            "crossed_circle", "circle", "pirate",
            "03b6e0fcb3499374a867c041f52298f0",
        ]),
        ("wait", (128.0, 128.0), wait_frames, delay_ms, [
            "watch", "clock", "0426c94ea35c87780ff01dc239897213",
        ]),
        ("progress", ptr_hot, progress_frames, delay_ms, [
            "left_ptr_watch", "half-busy",
            "00000000000000020006000e7e9ffc3f",
            "08e8e1c95fe2fc01f976f1e063a24ccd",
            "3ecb610c1bf2410f44200f48c40d3599",
        ]),
        ("help", ptr_hot, [SRC_ROOT / "help.svg"], 0, [
            "question_arrow", "left_ptr_help", "whats_this",
            "5c6cd98b3f3ebcb1f9c7f1c204630408",
            "d9ce0ab605698f320427677b458ad60b",
        ]),
        ("context-menu", (64.0, 48.0), [SRC_ROOT / "context-menu.svg"], 0, []),
        ("copy", ptr_hot, [SRC_ROOT / "copy.svg"], 0, [
            "dnd-copy", "1081e37283d90000800003c07f3ef6bf",
            "6407b0e94181790501fd1e167b474872",
            "b66166c04f8c3109214a4fbd64a50fc8",
        ]),
        ("alias", ptr_hot, [SRC_ROOT / "alias.svg"], 0, [
            "dnd-link", "link",
            "3085a0e285430894940527032f8b26df",
            "640fb0e74195791501fd1ed57b41487f",
            "a2a266d0498c3104214a47bd64ab0fc8",
        ]),
        ("zoom-in", (108.0, 108.0), [SRC_ROOT / "zoom-in.svg"], 0, [
            "f41c0e382c94c0958e07017e42b00462",
        ]),
        ("zoom-out", (108.0, 108.0), [SRC_ROOT / "zoom-out.svg"], 0, [
            "f41c0e382c97c0938e07017e42800402",
        ]),
        ("color-picker", (48.0, 208.0), [SRC_ROOT / "color-picker.svg"], 0, []),
        ("pencil", (48.0, 208.0), [SRC_ROOT / "pencil.svg"], 0, ["draft"]),
    ]


def xcursor_md5(name: str) -> str:
    return hashlib.md5(name.encode("utf-8")).hexdigest()


def render_svg_to_rgba(svg_path: Path, size: int, tmp_png: Path) -> Image.Image:
    subprocess.run(
        ["rsvg-convert", "-w", str(size), "-h", str(size), str(svg_path), "-o", str(tmp_png)],
        check=True,
    )
    return Image.open(tmp_png).convert("RGBA")


def write_xcursor_file(dest: Path, frames_by_size: list[tuple[int, int, int, int, int, int, bytes]]) -> None:
    """Write standard Xcursor binary file (`Xcur` v1.0, chunk type 0xfffd0002)."""
    n = len(frames_by_size)
    header_size = 16
    toc_size = n * 12
    offset = header_size + toc_size

    toc_entries = []
    chunks = []
    for nominal_size, w, h, xhot, yhot, delay, pixels in frames_by_size:
        toc_entries.append(struct.pack("<III", 0xFFFD0002, nominal_size, offset))
        chunk_hdr = struct.pack(
            "<IIIIIIIII",
            36,          # image chunk header length
            0xFFFD0002,  # XCURSOR_IMAGE_TYPE
            nominal_size,
            1,           # image version
            w,
            h,
            xhot,
            yhot,
            delay,
        )
        chunks.append(chunk_hdr + pixels)
        offset += len(chunk_hdr) + len(pixels)

    out_bytes = (
        struct.pack("<4sIII", b"Xcur", header_size, 0x10000, n)
        + b"".join(toc_entries)
        + b"".join(chunks)
    )
    dest.write_bytes(out_bytes)


def rgba_to_xcursor_pixels(img: Image.Image) -> bytes:
    """Convert RGBA Image to premultiplied little-endian 0xAARRGGBB byte stream."""
    raw = bytearray()
    pixels = img.get_flattened_data() if hasattr(img, "get_flattened_data") else img.getdata()
    for r, g, b, a in pixels:
        if a == 0:
            raw.extend(b"\x00\x00\x00\x00")
        elif a == 255:
            raw.extend(bytes((b, g, r, 255)))
        else:
            pr = (r * a + 127) // 255
            pg = (g * a + 127) // 255
            pb = (b * a + 127) // 255
            raw.extend(bytes((pb, pg, pr, a)))
    return bytes(raw)


def main() -> int:
    layout = load_layout()
    canvas_w = int(layout["frameSize"][0])
    canvas_h = int(layout["frameSize"][1])
    if canvas_w != 256 or canvas_h != 256:
        raise ValueError(f"Expected 256x256 source canvas, got {canvas_w}x{canvas_h}")

    cursors = build_cursor_specs(layout)
    with tempfile.TemporaryDirectory() as tmpdir_str:
        tmpdir = Path(tmpdir_str)
        hc_src = tmpdir / "hc_src"
        hc_out = tmpdir / "hc_out"
        hc_cursors = hc_src / "hyprcursors"
        hc_cursors.mkdir(parents=True)
        hc_out.mkdir(parents=True)

        (hc_src / "manifest.hl").write_text(
            f"name = {THEME_NAME}\n"
            "description = Geometric white and lime cursors\n"
            "version = 1.0\n"
            "cursors_directory = hyprcursors\n",
            encoding="utf-8",
        )

        stage = tmpdir / THEME_NAME
        xcur_dir = stage / "cursors"
        xcur_dir.mkdir(parents=True)

        rendered_cache: dict[tuple[Path, int], Image.Image] = {}

        for shape_name, (hx, hy), frame_paths, delay_ms, aliases in cursors:
            for fp in frame_paths:
                if not fp.is_file():
                    raise FileNotFoundError(f"Missing SVG source for {shape_name}: {fp}")

            shape_src = hc_cursors / shape_name
            shape_src.mkdir(parents=True, exist_ok=True)
            meta_lines = [
                "resize_algorithm = none",
                f"hotspot_x = {hx / float(canvas_w):.8f}",
                f"hotspot_y = {hy / float(canvas_h):.8f}",
            ]

            for fidx, src_svg in enumerate(frame_paths):
                frame_name = f"{shape_name}-{fidx + 1:02d}.svg" if len(frame_paths) > 1 else f"{shape_name}.svg"
                shutil.copy2(src_svg, shape_src / frame_name)
                if len(frame_paths) > 1:
                    meta_lines.append(f"define_size = {canvas_w}, {frame_name}, {delay_ms}")
                else:
                    meta_lines.append(f"define_size = {canvas_w}, {frame_name}")

            seen_overrides: set[str] = set()
            for alias in aliases:
                if len(alias) != 32 or not all(c in "0123456789abcdef" for c in alias):
                    if alias not in seen_overrides:
                        meta_lines.append(f"define_override = {alias}")
                        seen_overrides.add(alias)

            (shape_src / "meta.hl").write_text("\n".join(meta_lines) + "\n", encoding="utf-8")

            # Generate XCursor multi-size binary (consistent single rounding rule)
            xcur_frames = []
            for sz in SIZES:
                xhot = max(0, min(sz - 1, round(hx * sz / float(canvas_w))))
                yhot = max(0, min(sz - 1, round(hy * sz / float(canvas_h))))
                for fidx, src_svg in enumerate(frame_paths):
                    cache_key = (src_svg, sz)
                    if cache_key not in rendered_cache:
                        tmp_png = tmpdir / f"r_{len(rendered_cache)}_{sz}.png"
                        rendered_cache[cache_key] = render_svg_to_rgba(src_svg, sz, tmp_png)
                    img = rendered_cache[cache_key]
                    xcur_frames.append((sz, sz, sz, xhot, yhot, delay_ms, rgba_to_xcursor_pixels(img)))
            write_xcursor_file(xcur_dir / shape_name, xcur_frames)

            # Create X11/Wayland/legacy-hash symlinks in cursors/ without duplicates
            for alias in aliases:
                for target_alias in (alias, xcursor_md5(alias)):
                    link_path = xcur_dir / target_alias
                    if not link_path.exists() and not link_path.is_symlink():
                        os.symlink(shape_name, link_path)
            shape_md5 = xcur_dir / xcursor_md5(shape_name)
            if not shape_md5.exists() and not shape_md5.is_symlink():
                os.symlink(shape_name, shape_md5)

        # Compile native Hyprcursor .hlc archive set via hyprcursor-util
        subprocess.run(
            ["hyprcursor-util", "--create", str(hc_src), "--output", str(hc_out)],
            check=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        )
        compiled_theme = hc_out / f"theme_{THEME_NAME}"
        shutil.copytree(compiled_theme / "hyprcursors", stage / "hyprcursors")
        shutil.copy2(compiled_theme / "manifest.hl", stage / "manifest.hl")

        (stage / "index.theme").write_text(
            "[Icon Theme]\n"
            f"Name={THEME_NAME}\n"
            "Comment=Geometric white and lime cursors (MARATHON Tactical)\n"
            "Inherits=breeze_cursors,hicolor\n",
            encoding="utf-8",
        )
        (stage / "cursor.theme").write_text(
            "[Icon Theme]\n"
            f"Inherits={THEME_NAME}\n",
            encoding="utf-8",
        )

        if OUT_ROOT.exists():
            shutil.rmtree(OUT_ROOT)
        OUT_ROOT.parent.mkdir(parents=True, exist_ok=True)
        shutil.copytree(stage, OUT_ROOT, symlinks=True)

    print(f"Generated {len(cursors)} {THEME_NAME} cursor shapes (sizes {SIZES}) -> {OUT_ROOT}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
