#!/usr/bin/env python3
"""Generates the Android launcher icon resources from branding/app_icon_source.png.

Run from the repo root:  python3 branding/generate_android_icons.py  [--preview out.png]
Output: branding/android-res/  (copied into android/app/src/main/res by the CI workflow,
because android/ is regenerated on every CI run and is not committed).

The source is a finished rounded-square icon on a white surround, so:
  * legacy icons (API < 26)  = the rounded square itself, white surround made transparent;
  * adaptive icon (API 26+)  = foreground: the artwork with a soft edge, scaled so the
    drawing stays inside the 66dp safe zone; background: the artwork's own edge colours
    extended outward (so any launcher mask shows a seamless full-bleed icon).
Needs: numpy, scipy, Pillow.
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, 'app_icon_source.png')
OUT = os.path.join(HERE, 'android-res')

# density -> (legacy px for 48dp, adaptive layer px for 108dp)
DENSITIES = {
    'mdpi': (48, 108),
    'hdpi': (72, 162),
    'xhdpi': (96, 216),
    'xxhdpi': (144, 324),
    'xxxhdpi': (192, 432),
}
CANVAS = 1728            # 4 x xxxhdpi adaptive layer (108dp * 16)
RIM_ERODE = 20           # px (source res) dropped to remove the baked orange rim
FEATHER = 26             # px (source res) soft edge of the foreground
ART_SCALE = 0.88         # artwork scale on the canvas -> drawing sits inside the 66dp safe zone
CONTENT_CENTER = (625, 520)   # centre of the drawing in the source (cup/steam/swirl/badge)

ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
"""


def load_source():
    im = Image.open(SRC).convert('RGB')
    a = np.asarray(im).astype(np.float32)
    h, w = a.shape[:2]
    near_white = a.min(axis=2) >= 200
    lab, _ = ndi.label(near_white)
    outside = np.zeros((h, w), bool)
    for (y, x) in [(0, 0), (0, w - 1), (h - 1, 0), (h - 1, w - 1)]:
        if lab[y, x]:
            outside |= lab == lab[y, x]
    valid = ~outside
    valid = ndi.binary_fill_holes(valid)
    d = ndi.distance_transform_edt(valid)
    return a, valid, d


def smoothstep(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def fill_outside_color(a, valid):
    """RGB for transparent pixels = nearest valid pixel colour (no white fringes)."""
    idx = ndi.distance_transform_edt(~valid, return_distances=False, return_indices=True)
    return a[idx[0], idx[1]]


def legacy_icons(a, valid, d):
    ys, xs = np.where(valid)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    alpha = np.clip((d - 3.0) / 2.0, 0, 1)
    rgb = fill_outside_color(a, valid)
    rgba = np.dstack([rgb, alpha * 255.0]).clip(0, 255).astype(np.uint8)
    im = Image.fromarray(rgba, 'RGBA').crop((x0, y0, x1, y1))
    side = max(im.size)
    sq = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    sq.paste(im, ((side - im.width) // 2, (side - im.height) // 2))
    return {k: sq.resize((v[0], v[0]), Image.LANCZOS) for k, v in DENSITIES.items()}


def adaptive_layers(a, valid, d):
    h, w = valid.shape
    alpha = smoothstep((d - RIM_ERODE) / FEATHER)           # soft-edged artwork alpha
    size = int(round(w * ART_SCALE))
    art = Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGB').resize((size, size), Image.LANCZOS)
    al = Image.fromarray((alpha * 255).astype(np.uint8), 'L').resize((size, size), Image.LANCZOS)
    x0 = int(round(CANVAS / 2 - CONTENT_CENTER[0] * ART_SCALE))
    y0 = int(round(CANVAS / 2 - CONTENT_CENTER[1] * ART_SCALE))
    rgb = np.zeros((CANVAS, CANVAS, 3), np.float32)
    A = np.zeros((CANVAS, CANVAS), np.float32)
    # paste with clipping
    sx0, sy0 = max(0, -x0), max(0, -y0)
    dx0, dy0 = max(0, x0), max(0, y0)
    cw = min(size - sx0, CANVAS - dx0)
    ch = min(size - sy0, CANVAS - dy0)
    rgb[dy0:dy0 + ch, dx0:dx0 + cw] = np.asarray(art, np.float32)[sy0:sy0 + ch, sx0:sx0 + cw]
    A[dy0:dy0 + ch, dx0:dx0 + cw] = np.asarray(al, np.float32)[sy0:sy0 + ch, sx0:sx0 + cw] / 255.0

    # background plate: extend the artwork's own edge colours outward (nearest opaque-core pixel,
    # sampled from a lightly blurred copy so small details don't streak), then smooth the extension.
    q = 4
    n = CANVAS // q
    src = np.asarray(Image.fromarray(rgb.clip(0, 255).astype(np.uint8)).resize((n, n), Image.BOX), np.float32)
    wgt = np.asarray(Image.fromarray((A * 255).astype(np.uint8)).resize((n, n), Image.BOX), np.float32) / 255.0
    core = wgt > 0.97
    core = ndi.binary_erosion(core, iterations=3)             # stay clear of the soft edge
    luma = 0.299 * src[..., 0] + 0.587 * src[..., 1] + 0.114 * src[..., 2]
    core &= luma < 115                                         # background-like pixels only (no gold swirl / cream cup smear)
    wf = core.astype(np.float32)
    sig = 6
    num = np.stack([ndi.gaussian_filter(src[..., c] * wf, sig) for c in range(3)], axis=2)
    den = ndi.gaussian_filter(wf, sig)[..., None]
    blurred = num / np.maximum(den, 1e-6)                      # local colour, valid where core is dense
    idx = ndi.distance_transform_edt(~core, return_distances=False, return_indices=True)
    ext = blurred[idx[0], idx[1]]                              # nearest-core colour everywhere
    # smooth only the extension (keeps the colour exact at the seam, removes streaks further out)
    dist = ndi.distance_transform_edt(~core)
    smooth = np.stack([ndi.gaussian_filter(ext[..., c], 14) for c in range(3)], axis=2)
    t = np.clip(dist / 24.0, 0, 1)[..., None]
    result = (1 - t) * ext + t * smooth
    plate = np.asarray(Image.fromarray(result.clip(0, 255).astype(np.uint8)).resize((CANVAS, CANVAS), Image.BICUBIC))
    fg = np.dstack([rgb, A * 255.0]).clip(0, 255).astype(np.uint8)
    fg_im = Image.fromarray(fg, 'RGBA')
    bg_im = Image.fromarray(plate, 'RGB')
    return fg_im, bg_im


def write_all(preview=None):
    a, valid, d = load_source()
    leg = legacy_icons(a, valid, d)
    fg, bg = adaptive_layers(a, valid, d)
    for dens, (lp, ap) in DENSITIES.items():
        folder = os.path.join(OUT, f'mipmap-{dens}')
        os.makedirs(folder, exist_ok=True)
        leg[dens].save(os.path.join(folder, 'ic_launcher.png'), optimize=True)
        fg.resize((ap, ap), Image.LANCZOS).save(os.path.join(folder, 'ic_launcher_foreground.png'), optimize=True)
        bg.resize((ap, ap), Image.LANCZOS).save(os.path.join(folder, 'ic_launcher_background.png'), optimize=True)
    anydpi = os.path.join(OUT, 'mipmap-anydpi-v26')
    os.makedirs(anydpi, exist_ok=True)
    with open(os.path.join(anydpi, 'ic_launcher.xml'), 'w', encoding='utf-8') as f:
        f.write(ADAPTIVE_XML)
    if preview:
        make_preview(fg, bg, leg['xxxhdpi'], preview)


def make_preview(fg, bg, legacy, path):
    """Adaptive icon under 3 launcher masks + safe-zone check + legacy icon on light/dark."""
    S = 432  # preview px per adaptive layer (108dp)
    full = bg.resize((S, S), Image.LANCZOS).convert('RGBA')
    full.alpha_composite(fg.resize((S, S), Image.LANCZOS))
    vis = int(S * 72 / 108)
    off = (S - vis) // 2
    crop = full.crop((off, off, off + vis, off + vis))

    def mask(kind):
        m = Image.new('L', (vis * 4, vis * 4), 0)
        yy, xx = np.mgrid[0:vis * 4, 0:vis * 4]
        cx = cy = vis * 2
        r = vis * 2
        u = (xx - cx + 0.5) / r
        v = (yy - cy + 0.5) / r
        if kind == 'circle':
            inside = (u * u + v * v) <= 1
        elif kind == 'squircle':
            inside = (np.abs(u) ** 4 + np.abs(v) ** 4) <= 1
        else:  # rounded square
            rr = 0.38
            ax, ay = np.abs(u), np.abs(v)
            cxn = np.clip(ax - (1 - rr), 0, None)
            cyn = np.clip(ay - (1 - rr), 0, None)
            inside = (cxn ** 2 + cyn ** 2) <= rr ** 2
        m = Image.fromarray((inside * 255).astype(np.uint8), 'L').resize((vis, vis), Image.LANCZOS)
        return m

    tiles = []
    for kind in ['circle', 'squircle', 'round']:
        t = Image.new('RGBA', (vis + 40, vis + 40), (235, 235, 235, 255))
        icon = crop.copy()
        icon.putalpha(mask(kind))
        t.alpha_composite(icon, (20, 20))
        tiles.append(t)
    # safe zone overlay (66dp circle) on the unmasked visible crop
    chk = crop.copy().convert('RGBA')
    from PIL import ImageDraw
    dr = ImageDraw.Draw(chk)
    sz = int(S * 66 / 108)
    o = (vis - sz) // 2
    dr.ellipse((o, o, o + sz, o + sz), outline=(0, 255, 255, 255), width=2)
    t = Image.new('RGBA', (vis + 40, vis + 40), (235, 235, 235, 255))
    t.alpha_composite(chk, (20, 20))
    tiles.append(t)
    for bgc in [(255, 255, 255, 255), (30, 30, 30, 255)]:
        t = Image.new('RGBA', (vis + 40, vis + 40), bgc)
        lg = legacy.resize((vis, vis), Image.LANCZOS)
        t.alpha_composite(lg, (20, 20))
        tiles.append(t)
    W = sum(t.width for t in tiles)
    sheet = Image.new('RGBA', (W, tiles[0].height), (255, 255, 255, 255))
    x = 0
    for t in tiles:
        sheet.paste(t, (x, 0))
        x += t.width
    sheet.convert('RGB').save(path)


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--preview')
    args = ap.parse_args()
    write_all(args.preview)
    print('ok', OUT)
