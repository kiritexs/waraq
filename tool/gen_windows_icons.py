# Copyright (c) 2026 Kiritex. All rights reserved.
# SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
# Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

"""Draws Waraq's mark for Windows: the app icon and the installer's images.

The mark is the Android one, from the same numbers, so the two cannot
drift: android/app/src/main/res/drawable/ic_launcher_foreground.xml (two
leaves on a 108-unit canvas) on the indigo tile of
android/app/src/main/res/values/colors.xml. The legacy launcher PNG is
that canvas scaled to the full icon, with the tile inset 1/12 per side
and its corners rounded to 1/5 of its width; this keeps those
proportions.

Writes:
  windows/runner/resources/app_icon.ico   (16-256 px; waraq.exe and setup)
  windows/installer/wizard-small-*.png    (wizard page header)
  windows/installer/wizard-large-*.png    (welcome / finish page panel)

Run from the repo root after changing the mark (needs Pillow):
  python tool/gen_windows_icons.py
then rebuild the app, since the .ico is compiled into waraq.exe.
"""

from pathlib import Path

from PIL import Image, ImageDraw

INDIGO = (0x4F, 0x46, 0xE5)
NEAR_LEAF = (0xFF, 0xFF, 0xFF)
FAR_LEAF = (0xC7, 0xD2, 0xFE)

# ic_launcher_foreground.xml, in its 108-unit viewport.
CANVAS = 108
LEAVES = [
    (NEAR_LEAF, [(32, 33), (53, 39), (53, 75), (32, 69)]),
    (FAR_LEAF, [(76, 33), (55, 39), (55, 75), (76, 69)]),
]

SUPERSAMPLE = 8
ROOT = Path(__file__).resolve().parent.parent


def _leaves(draw, scale, dx=0.0, dy=0.0):
    for colour, points in LEAVES:
        draw.polygon([(dx + x * scale, dy + y * scale) for x, y in points], fill=colour)


def icon(size):
    """The tile with the mark, transparent around it."""
    s = size * SUPERSAMPLE
    img = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    inset = s / 12
    draw.rounded_rectangle(
        [inset, inset, s - inset, s - inset],
        radius=(s - 2 * inset) / 5,
        fill=INDIGO,
    )
    _leaves(draw, s / CANVAS)
    return img.resize((size, size), Image.LANCZOS)


def wizard_small(size):
    """The icon on the wizard header's white."""
    img = Image.new('RGB', (size, size), (255, 255, 255))
    img.paste(icon(size), (0, 0), icon(size))
    return img


def wizard_large(width, height):
    """The welcome / finish panel: the leaves alone on indigo."""
    w, h = width * SUPERSAMPLE, height * SUPERSAMPLE
    img = Image.new('RGB', (w, h), INDIGO)
    draw = ImageDraw.Draw(img)
    # The mark's 44 x 42 units take about 60 % of the panel's width.
    scale = w * 0.6 / 44
    _leaves(draw, scale, dx=w / 2 - 54 * scale, dy=h / 2 - 54 * scale)
    return img.resize((width, height), Image.LANCZOS)


def main():
    sizes = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]
    master = icon(256)
    master.save(
        ROOT / 'windows/runner/resources/app_icon.ico',
        sizes=[(n, n) for n in sizes],
        append_images=[icon(n) for n in sizes if n != 256],
    )
    out = ROOT / 'windows/installer'
    # One per display scale Inno Setup picks from (100 % to 250 %).
    for n in (55, 69, 83, 110, 138):
        wizard_small(n).save(out / f'wizard-small-{n}.png', optimize=True)
    for w, h in ((164, 314), (246, 471), (328, 628), (410, 785)):
        wizard_large(w, h).save(out / f'wizard-large-{w}.png', optimize=True)
    print('wrote app_icon.ico and the wizard images')


if __name__ == '__main__':
    main()
