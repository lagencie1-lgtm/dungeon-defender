"""Each battle map's own light and mood (Lemp 2026-12-16): measures a mood take and lays out its judge sheets.

  python scripts/map_tour.py <take> --mood --front      films the take (no HUD; views vista, vista2, wide, lanes)
  python scripts/map_mood.py measure <take> [<before>]  the rules below, from the stills
  python scripts/map_mood.py sheets <take>              phone-size sheets for the blind judge:
                                                        reviews/maps/mood/<take>-<Map>.jpg and <take>-all.jpg

Rules (src/shared/MapMood.luau keeps them):
  1. bright: a map's mean brightness (lane views, 0-255) is at least 72 and no more than 4% under the
     <before> take (before: fortress 74, cliffs 73, the others 98-112; a fortress lifted to 87-96 read as a pink
     wash to two blind judges, so the floor is the old fortress, not the hub);
  2. not washed out: under 2% of the lane views' pixels are blown out (all channels over 250);
  3. its own family: any two maps share at most 40% of their colours (lane views; each pixel's Lab a,b put in
     a 10 x 10 grid, the two grids' overlap). Before this work: forest and cliffs 45%, caves and crypt 26%.
     (Mean colours were tried first and failed: every lane view averages to the same brown-olive.)
"""
import glob
import itertools
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IMG = os.path.join(ROOT, "reviews", "maps", "img")
OUT = os.path.join(ROOT, "reviews", "maps", "mood")
MAPS = ["CursedForest", "MagmaFortress", "CrystalCaves", "StormspireCliffs", "SunkenCrypt"]
LANES = ["lane2", "lane4", "lane6"]
VIEWS = ["hero", "vista", "vista2", "wide", "lane2", "lane4", "lane6"]
PHONE = 844  # an iPhone 13's width in points: the size the judge sees


def lab(rgb):
    """mean sRGB (0-255) -> CIE Lab"""
    c = np.asarray(rgb, float) / 255
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = m @ c / np.array([0.9505, 1.0, 1.089])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.array([116 * f[1] - 16, 500 * (f[0] - f[1]), 200 * (f[1] - f[2])])


def ab_grid(a):
    """the share of pixels in each cell of a 10 x 10 grid over Lab a,b (-50..50); greys and colours both count"""
    c = a / 255
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = c @ m.T / np.array([0.9505, 1.0, 1.089])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    aa, bb = 500 * (f[:, 0] - f[:, 1]), 200 * (f[:, 1] - f[:, 2])
    h, _, _ = np.histogram2d(np.clip(aa, -50, 49.9), np.clip(bb, -50, 49.9), bins=10, range=[[-50, 50], [-50, 50]])
    return h / h.sum()


def stats(take):
    out = {}
    for m in MAPS:
        px = []
        for v in LANES:
            p = os.path.join(IMG, f"{take}-{m}-{v}.jpg")
            if os.path.exists(p):
                px.append(np.asarray(Image.open(p).convert("RGB").resize((320, 148))).reshape(-1, 3))
        if not px:
            continue
        a = np.concatenate(px).astype(float)
        luma = a @ np.array([0.2126, 0.7152, 0.0722])
        out[m] = {"luma": luma.mean(), "blown": (a.min(axis=1) > 250).mean() * 100, "rgb": a.mean(axis=0), "grid": ab_grid(a)}
    return out


def measure(take, before=None):
    s = stats(take)
    b = stats(before) if before else {}
    fails = 0
    for m, v in s.items():
        notes = []
        if v["luma"] < 72:
            notes.append("TOO DARK")
        if m in b and v["luma"] < b[m]["luma"] * 0.96:
            notes.append("DARKER than %s (%.0f)" % (before, b[m]["luma"]))
        if v["blown"] > 2:
            notes.append("BLOWN OUT")
        fails += len(notes)
        was = " (before %.0f)" % b[m]["luma"] if m in b else ""
        print("%-17s brightness %5.1f%s  blown %.2f%%  mean rgb %3.0f %3.0f %3.0f  %s" % (
            m, v["luma"], was, v["blown"], *v["rgb"], " ".join(notes) or "ok"))
    for x, y in itertools.combinations(s, 2):
        if np.allclose(s[x]["rgb"], s[y]["rgb"], atol=0.5):
            # (Studio stops drawing when its window loses the foreground: the film is one frozen frame from there on)
            fails += 1
            print("  %s and %s are the same pictures: FROZEN TAKE, film again" % (x, y))
        share = float(np.minimum(s[x]["grid"], s[y]["grid"]).sum()) * 100
        was = ""
        if x in b and y in b:
            was = " (before %.0f%%)" % (float(np.minimum(b[x]["grid"], b[y]["grid"]).sum()) * 100)
        bad = share > 40
        fails += bad
        print("  %-17s vs %-17s shared colours %3.0f%%%s %s" % (x, y, share, was, "TOO ALIKE" if bad else "ok"))
    print("FAIL %d" % fails if fails else "PASS")


def sheets(take):
    os.makedirs(OUT, exist_ok=True)
    rows = []
    for m in MAPS:
        ims = []
        for v in VIEWS:
            p = os.path.join(IMG, f"{take}-{m}-{v}.jpg")
            if os.path.exists(p):
                im = Image.open(p).convert("RGB")
                ims.append((v, im.resize((PHONE, round(im.height * PHONE / im.width)), Image.LANCZOS)))
        if not ims:
            continue
        h = ims[0][1].height
        cols = 2
        sheet = Image.new("RGB", (cols * PHONE, ((len(ims) + 1) // 2) * h), (16, 16, 16))
        for i, (v, im) in enumerate(ims):
            sheet.paste(im, ((i % cols) * PHONE, (i // cols) * h))
        sheet.save(os.path.join(OUT, f"{take}-{m}.jpg"), quality=92)
        rows.append([im for v, im in ims if v in ("vista", "lane4", "wide")])
    if rows:
        w = 600
        h = round(rows[0][0].height * w / PHONE)
        every = Image.new("RGB", (w * 3, h * len(rows)), (16, 16, 16))
        for r, row in enumerate(rows):
            for c, im in enumerate(row):
                every.paste(im.resize((w, h), Image.LANCZOS), (c * w, r * h))
        every.save(os.path.join(OUT, f"{take}-all.jpg"), quality=90)
        print(os.path.join(OUT, f"{take}-all.jpg"))


if __name__ == "__main__":
    if sys.argv[1] == "measure":
        measure(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
    else:
        sheets(sys.argv[2])
