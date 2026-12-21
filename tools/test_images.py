#!/usr/bin/env python3
#
# Copyright (c) Riverdi Sp. z o.o. sp. k. <riverdi@riverdi.com>
#
"""Prepare the test images for the flash test ('make FLASH_TEST=<level>').

  tools/test_images.py add PATH...   add the images as new numbered folders
  tools/test_images.py set PATH...   replace everything in test_images/

PATH is a .png, .jpg or .jpeg file, or a folder: then every such image
directly in it (not in subfolders), in name order.

Each image goes into its own folder, test_images/<n>/, with one version per
display size (320x240, 480x272, 800x480, 1024x600, 1280x800):

  <W>x<H>.inc    the image for the firmware: a C initializer list
                 { folder, width, height, scale, RGB565 pixels... }
  <W>x<H>.png    preview of what the display shows
  manifest.json  source, settings and sizes

The image is cropped to fill the display (centred), then shrunk by a scale
that is a multiple of 8, so that it fits the firmware (--max-bytes). The
firmware turns every pixel into scale x scale pixels of solid-colour 8x8 ASTC
blocks, which it writes to the flash and draws full-screen, so the display
shows a mosaic.

'add' numbers the new folders after the highest folder that holds files;
empty numbered folders are reused, gaps are never filled. 'set' numbers from
0. All images are processed first, in build/; test_images/ is changed only
when every one of them succeeded.
"""

import argparse
import hashlib
import json
import math
import re
import shutil
import sys
import zlib
from pathlib import Path

try:
    import PIL
    from PIL import Image, ImageOps
except ImportError:
    sys.stderr.write("test_images.py needs Pillow: sudo apt install python3-pil\n")
    sys.exit(3)

# display sizes of the Riverdi modules, see riverdi_modules/modules.h
SIZES = [(320, 240), (480, 272), (800, 480), (1024, 600), (1280, 800)]

EXTENSIONS = {".png", ".jpg", ".jpeg"}

# per image and display size; two images fit next to the flash test on the
# STM32F031 (32 KB of flash)
DEFAULT_MAX_BYTES = 4096

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "test_images"
STAGING = ROOT / "build" / "test_images.staging"

VERSION = 1


class Failure(Exception):
    pass


def collect(paths):
    """The image files named by the command line, in order."""
    files = []
    for arg in paths:
        p = Path(arg)
        if p.is_dir():
            found = sorted(
                (f for f in p.iterdir()
                 if f.is_file() and not f.name.startswith(".")
                 and f.suffix.lower() in EXTENSIONS),
                key=lambda f: f.name)
            if not found:
                raise Failure(f"{arg}: no .png, .jpg or .jpeg images in this folder")
            files.extend(found)
        elif p.is_file():
            if p.suffix.lower() not in EXTENSIONS:
                raise Failure(f"{arg}: not a .png, .jpg or .jpeg file")
            files.append(p)
        else:
            raise Failure(f"{arg}: no such file or folder")
    return files


def load(path):
    """The image as RGB, upright, transparency over black."""
    try:
        with Image.open(path) as im:
            im.load()
            im = ImageOps.exif_transpose(im)
            if im.mode in ("I;16", "I;16B", "I;16L", "I;16N", "I"):
                # 16-bit greyscale: Pillow would clip it to white. Its tRNS
                # colour key is a 16-bit value, so apply it here.
                key = im.info.get("transparency")
                wide = im.convert("I")
                im = wide.point(lambda v: v / 256).convert("L")
                im.info.pop("transparency", None)
                if isinstance(key, int):
                    values = memoryview(wide.tobytes()).cast("i")  # mode "I": int32
                    mask = Image.frombytes("L", im.size,
                                           bytes(0 if v == key else 255 for v in values))
                    im = Image.composite(im, Image.new("L", im.size, 0), mask)
            if im.mode in ("RGBA", "LA", "PA") or "transparency" in im.info:
                im = im.convert("RGBA")
                black = Image.new("RGBA", im.size, (0, 0, 0, 255))
                im = Image.alpha_composite(black, im)
            return im.convert("RGB")
    except Image.DecompressionBombError as e:
        raise Failure(f"{path}: the image is too large, shrink it first ({e})")
    except (OSError, ValueError) as e:
        raise Failure(f"{path}: cannot read the image ({e})")


def scale_for(width, height, max_bytes):
    """The smallest scale (a multiple of 8) that fits max_bytes."""
    for scale in range(8, 8 * 256, 8):
        w, h = math.ceil(width / scale), math.ceil(height / scale)
        if w * h * 2 <= max_bytes:
            return scale, w, h
    raise Failure(f"--max-bytes {max_bytes} is too small")


def rgb565(r, g, b):
    return ((r * 31 + 127) // 255) << 11 | ((g * 63 + 127) // 255) << 5 | ((b * 31 + 127) // 255)


def rgb888(c):
    r, g, b = (c >> 11) & 31, (c >> 5) & 63, c & 31
    return (r << 3 | r >> 2, g << 2 | g >> 4, b << 3 | b >> 2)


def astc_crc32(pixels, w, h, m):
    """CRC-32 of the ASTC data the firmware makes: void-extent blocks in
    EVE's 2x2 order (0,0) (0,1) (1,1) (1,0), see astc_tile2()."""
    bw, bh = w * m, h * m

    def block(i, j):
        r, g, b = rgb888(pixels[(j // m) * w + i // m])
        return bytes([0xFC, 0xFD, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
                      r, r, g, g, b, b, 0xFF, 0xFF])

    crc = 0
    for j in range(0, bh - 1, 2):
        for i in range(0, bw, 2):
            crc = zlib.crc32(block(i, j), crc)
            crc = zlib.crc32(block(i, j + 1), crc)
            if i + 1 < bw:
                crc = zlib.crc32(block(i + 1, j + 1), crc)
                crc = zlib.crc32(block(i + 1, j), crc)
    if bh & 1:
        for i in range(bw):
            crc = zlib.crc32(block(i, bh - 1), crc)
    return crc, bw * bh * 16


def process(src, folder, dest, max_bytes):
    """Writes test_images/<folder>/ for one source image into dest."""
    im = load(src)
    dest.mkdir(parents=True)
    entries = []

    for width, height in SIZES:
        scale, w, h = scale_for(width, height, max_bytes)
        m = scale // 8
        small = ImageOps.fit(im, (w, h), method=Image.Resampling.LANCZOS, centering=(0.5, 0.5))
        raw = small.tobytes()
        pixels = [rgb565(raw[i], raw[i + 1], raw[i + 2]) for i in range(0, len(raw), 3)]

        name = f"{width}x{height}"
        # ASCII only, and nothing that ends the C comment early
        safe = src.name.encode("ascii", "backslashreplace").decode("ascii").replace("*/", "*\\/")
        lines = [
            f"/* test_images/{folder}/{name}.inc, generated by tools/test_images.py, do not edit",
            f" * source {safe}, display {name}, scale {scale}: {w}x{h} RGB565 pixels */",
            f"{folder}, {w}, {h}, {scale},",
        ]
        for i in range(0, len(pixels), 12):
            lines.append(", ".join(f"0x{p:04X}" for p in pixels[i:i + 12]) + ",")
        (dest / f"{name}.inc").write_text("\n".join(lines) + "\n", encoding="ascii")

        preview = Image.new("RGB", (w, h))
        preview.putdata([rgb888(p) for p in pixels])
        preview = preview.resize((w * scale, h * scale), Image.Resampling.NEAREST)
        # the firmware centres the block grid, which may overhang the screen
        x0 = (w * scale - width) // 2
        y0 = (h * scale - height) // 2
        preview.crop((x0, y0, x0 + width, y0 + height)).save(dest / f"{name}.png", optimize=True)

        crc, flash_bytes = astc_crc32(pixels, w, h, m)
        entries.append({
            "display": name,
            "scale": scale,
            "width": w,
            "height": h,
            "file": f"{name}.inc",
            "bytes": w * h * 2,
            "preview": f"{name}.png",
            "astc_8x8_bytes": flash_bytes,
            "astc_8x8_crc32": f"{crc:08X}",
        })

    manifest = {
        "generator": "tools/test_images.py",
        "version": VERSION,
        "folder": folder,
        "source": src.name,
        "source_sha256": hashlib.sha256(src.read_bytes()).hexdigest(),
        "source_size": list(im.size),
        "fit": "fill the display, centre crop",
        "max_bytes": max_bytes,
        "pillow": PIL.__version__,
        "images": entries,
    }
    (dest / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="ascii")
    return entries


def numbered(path):
    """A folder named by a decimal number without leading zeros (the same rule
    as the makefile), not a link."""
    return path.is_dir() and not path.is_symlink() \
        and re.fullmatch(r"0|[1-9][0-9]*", path.name) is not None


def first_number():
    """'add': after the highest numbered folder that holds anything."""
    used = [int(p.name) for p in OUT.iterdir() if numbered(p) and any(p.iterdir())] \
        if OUT.is_dir() else []
    return max(used) + 1 if used else 0


def remove(path):
    """Removes a file, a link (never followed) or a folder."""
    if path.is_symlink() or not path.is_dir():
        path.unlink()
    else:
        shutil.rmtree(path)


def main():
    parser = argparse.ArgumentParser(
        description="Prepare the test images for the flash test (make FLASH_TEST=<level>).",
        epilog="See the top of this script for the details.")
    parser.add_argument("--dry-run", action="store_true",
                        help="process the images and report, but change nothing")
    parser.add_argument("--max-bytes", type=int, default=DEFAULT_MAX_BYTES,
                        help=f"largest image in the firmware, per display size "
                             f"(default: {DEFAULT_MAX_BYTES})")
    sub = parser.add_subparsers(dest="command", required=True)
    for name, text in (("add", "add images as new numbered folders"),
                       ("set", "replace everything in test_images/ with these images")):
        p = sub.add_parser(name, help=text, description=text)
        p.add_argument("paths", nargs="+", metavar="PATH", help="image file or folder of images")
        p.add_argument("--dry-run", action="store_true", default=argparse.SUPPRESS,
                       help="process the images and report, but change nothing")
        p.add_argument("--max-bytes", type=int, default=argparse.SUPPRESS,
                       help="largest image in the firmware, per display size")
    args = parser.parse_args()

    try:
        if OUT.exists() and (OUT.is_symlink() or not OUT.is_dir()):
            raise Failure(f"{OUT} is not a folder")

        files = collect(args.paths)
        start = 0 if args.command == "set" else first_number()

        # everything is processed before test_images/ is touched
        if STAGING.is_symlink() or STAGING.exists():
            remove(STAGING)
        STAGING.mkdir(parents=True)
        try:
            for i, src in enumerate(files):
                folder = start + i
                entries = process(src, folder, STAGING / str(folder), args.max_bytes)
                sizes = ", ".join(f"{e['display']}: {e['width']}x{e['height']}/{e['scale']} "
                                  f"{e['bytes']} B" for e in entries)
                print(f"test_images/{folder} <- {src} ({sizes})")

            if args.dry_run:
                print("Dry run: test_images/ is unchanged")
                return 0

            if args.command == "add":
                for i in range(len(files)):
                    dest = OUT / str(start + i)
                    if (dest.is_symlink() or dest.exists()) and \
                            not (numbered(dest) and not any(dest.iterdir())):
                        raise Failure(f"{dest} exists and is not an empty folder")

            OUT.mkdir(exist_ok=True)
            if args.command == "set":
                for p in sorted(OUT.iterdir()):
                    if not numbered(p):
                        print(f"Removing test_images/{p.name} (not an image folder)")
                    remove(p)
            for i in range(len(files)):
                dest = OUT / str(start + i)
                if dest.is_symlink() or dest.exists():
                    if numbered(dest) and not any(dest.iterdir()):
                        dest.rmdir()
                    else:
                        raise Failure(f"{dest} exists and is not an empty folder")
                shutil.move(str(STAGING / str(start + i)), str(dest))
        finally:
            shutil.rmtree(STAGING, ignore_errors=True)

        print(f"{len(files)} image(s) in test_images/; rebuild with FLASH_TEST=RANDOM, FULL or FULL_AND_BOOT to use them")
        return 0

    except Failure as e:
        sys.stderr.write(f"test_images.py: {e}\n")
        return 1


if __name__ == "__main__":
    sys.exit(main())
