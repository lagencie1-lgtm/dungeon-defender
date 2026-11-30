"""Labeled comparison sheet for the phone-scale detail pass (2026-11-30): one row per tower level, columns
"painting" | "before" | "after", each at phone size (the stand-in's pixels) and, beside it, the same picture 3x
bigger so a person can see what changed. Numbers under each row: sharpness against the painting.
  python scripts/proxy_sheet.py <before dir> <after dir> out.png kind1:level kind2:level ..."""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2  # noqa: E402
from proxy_measure import load_proxy, painting, stats  # noqa: E402

before, after, out = sys.argv[1:4]
items = [a.split(":") for a in sys.argv[4:]]
H = 150   # cell height for the phone-size picture area
Z = 3
try:
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 18)
    small = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 14)
except OSError:
    font = small = ImageFont.load_default()


def crop_tower(path):
    im = Image.open(path).convert("RGBA")
    bb = im.getbbox()
    return im.crop(bb)


def cell(im, h):
    """the picture at phone size (h = its height on the phone) and 3x"""
    k = h / im.height
    small_ = im.resize((max(1, int(im.width * k)), h), Image.LANCZOS)
    big = small_.resize((small_.width * Z, small_.height * Z), Image.NEAREST)
    return small_, big


rows = []
for kind, lv in items:
    pics, nums = [], []
    pb = os.path.join(before, f"{kind}{lv}.png")
    pa = os.path.join(after, f"{kind}{lv}.png")
    tb, ta = crop_tower(pb), crop_tower(pa)
    h = tb.height
    pt = Image.open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "art", "ref3d", f"tower_{kind}_l{lv}.png")).convert("RGBA")
    arr = np.asarray(pt)
    m = arr[..., :3].astype(int).sum(-1) < 3 * 235
    ys, xs = np.nonzero(m)
    pt = pt.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
    for label, im, path in (("painting", pt, None), ("before", tb, pb), ("after", ta, pa)):
        s_, b_ = cell(im, h)
        txt = label
        if path:
            img, mk = load_proxy(path)
            yy = np.nonzero(mk)[0]
            crop, cm = painting(kind, int(lv), yy.max() - yy.min() + 1)
            r = stats(img, mk)[0] / stats(crop, cm)[0]
            txt = f"{label}  (fine contrast {r:.2f}x painting)"
        pics.append((txt, s_, b_))
    rows.append((f"{kind} level {lv}", pics))
colw = max(max(s.width + b.width + 30 for _, s, b in p) for _, p in rows)
colw = max(colw, 330)
rowh = max(max(b.height for _, s, b in p) for _, p in rows) + 60
W, Ht = 160 + 3 * colw, 50 + rowh * len(rows)
sheet = Image.new("RGB", (W, Ht), (255, 255, 255))
d = ImageDraw.Draw(sheet)
for j, lab in enumerate(("painting (target)", "before (current geometry)", "after (this round)")):
    d.text((160 + j * colw + 8, 14), lab, fill=(0, 0, 0), font=font)
for i, (name, pics) in enumerate(rows):
    y = 50 + i * rowh
    d.text((8, y + 10), name, fill=(0, 0, 0), font=font)
    d.text((8, y + 36), "left: phone size", fill=(90, 90, 90), font=small)
    d.text((8, y + 54), "right: 3x", fill=(90, 90, 90), font=small)
    for j, (txt, s_, b_) in enumerate(pics):
        x = 160 + j * colw + 8
        sheet.paste(s_, (x, y + 30 + b_.height - s_.height), s_)
        sheet.paste(b_, (x + s_.width + 12, y + 30), b_)
        d.text((x, y + 6), txt, fill=(40, 40, 40), font=small)
    d.line([(0, y), (W, y)], fill=(200, 200, 200))
sheet.save(out)
print("SHEET", out)
