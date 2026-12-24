"""The weak 2D pictures painted again (2026-12-24, reviews/redo-20261224). Codex paints on one flat key colour, this cuts it out.
  python scripts/redo_icons.py            paints what is missing in tools/redo/icons/
  python scripts/redo_icons.py shield     the seamless hexagon texture is drawn by numbers, not painted"""
import concurrent.futures as cf
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import redo_paint as R  # noqa: E402
import prop_paint as P  # noqa: E402

OUT = os.path.join(ROOT, "tools", "redo", "icons")
HOW = ("Paint one game icon as a square 1024x1024 picture and save it as {name}. Image 1 is the old icon (keep what it shows, its angle and its "
       "family look), the last image is the style. Hand-painted, chunky, saturated, light from the top left, a clear dark outline shape, readable "
       "at 40 pixels. {how} No text, no frame, no ground, no shadow on the ground. The whole background is one perfectly flat {key} colour with "
       "nothing else in it, the object is centred and fills about 88 percent. Make no other files.")
ICONS = {
    "item_mail": ("art/icons/item_mail.png", "magenta", "A chain mail shirt: clean straight hem, two distinct short sleeves, fewer and larger interlocking silver steel rings in tidy staggered rows, cool bright highlights, deep blue-grey shadows, the plain gold collar stays."),
    "scrap": ("art/icons/scrap.png", "magenta", "A pile of exactly three parts: one large gold gear in front, one smaller cool steel gear, one bent turquoise metal plate behind them. Open round holes in the gears, deep contact shadows between the parts, no loose bolts, no rust speckles."),
    "unit_ancientrootwall": ("art/icons/units/unit_ancientrootwall.png", "green", "A log barricade seen almost from the front: three broad pointed posts, dark plum horizontal logs, one oversized crimson round shield with a gold rim and a bright gold boss in the middle, two or three broad ivory-pink roots, exactly two big pink flowers. No log ends."),
    "unit_dragonmawcannon": ("art/icons/units/unit_dragonmawcannon.png", "green", "A round tower with three dragon head cannons seen almost from the front: one raised big head in the middle, two lower heads turned outward, clear gaps between them. Deep burgundy scales, few gold fittings, every open mouth has a bright yellow-orange core with a dark rim."),
    "unit_titanballista": ("art/icons/units/unit_titanballista.png", "green", "A round fortress tower with ONE oversized dark burgundy ballista on top, broad gold fittings, one bright steel bolt that stands out clearly. A pink stone parapet of chunky evenly spaced blocks with dark joints, one pink banner with a white star."),
}
SCENE = ("Paint a square 1024x1024 game picture and save it as {name}. Image 1 is the old picture (same place, same weather, same style), the last image "
         "is the style. {how} Hand-painted, no text, no frame. Make no other files.")
NEST = ("A closer, slightly overhead view of a giant storm eagle's nest on a rock: a large oval nest fills most of the picture, its dark empty centre is clearly "
        "visible, a few thick golden-brown interwoven branches make the rim, only low stone prongs round it, hardly any snow, a dim stormy sky with one faint lightning far behind.")
KEYS = {"magenta": ((255, 0, 255), "pure magenta #FF00FF"), "green": ((0, 255, 0), "pure green #00FF00")}


def cut(src, out, key):
    a = np.asarray(Image.open(src).convert("RGB")).astype(float)
    k = a[[2, 2, -3, -3], [2, -3, 2, -3]].mean(0)
    if key == "green":
        strength = a[..., 1] - np.maximum(a[..., 0], a[..., 2])
        full = k[1] - max(k[0], k[2])
    else:
        strength = np.minimum(a[..., 0], a[..., 2]) - a[..., 1]
        full = min(k[0], k[2]) - k[1]
    alpha = 1 - np.clip((strength / full - 0.12) / 0.7, 0, 1)
    rgb = np.clip((a - k * (1 - alpha[..., None])) / np.maximum(alpha[..., None], 0.05), 0, 255)
    if key == "green":
        rgb[..., 1] = np.where(alpha < 0.98, np.minimum(rgb[..., 1], np.maximum(rgb[..., 0], rgb[..., 2])), rgb[..., 1])
    rgb[alpha < 0.02] = 0
    im = Image.fromarray(np.dstack([rgb, alpha * 255]).astype("uint8"), "RGBA")
    im.save(out)
    print("CUT", os.path.basename(out), "bare", round(float((alpha < 0.02).mean()), 2), flush=True)


def one(name):
    ref, key, how = ICONS[name]
    out = os.path.join(OUT, name + "_raw_painted.png")
    if not os.path.exists(out):
        flat = Image.new("RGB", (1024, 1024), KEYS[key][0])
        old = Image.open(os.path.join(ROOT, ref)).convert("RGBA").resize((900, 900), Image.LANCZOS)
        flat.paste(old, (62, 62), old)
        flat.save(os.path.join(OUT, name + "_old.png"))
        R.codex(name, HOW.replace("{how}", how).replace("{key}", KEYS[key][1]), out, [os.path.join(OUT, name + "_old.png"), P.STYLE])
    cut(out, os.path.join(OUT, name + ".png"), key)


def nest():
    out = os.path.join(OUT, "raid_banner_rocseyrie_painted.png")
    if not os.path.exists(out):
        R.codex("raid_banner_rocseyrie", SCENE.replace("{how}", NEST), out, [os.path.join(ROOT, "art", "raid_pictures", "raid_banner_rocseyrie.png"), P.STYLE])
    Image.open(out).save(os.path.join(OUT, "raid_banner_rocseyrie.png"))


def shield(size=1024, across=4, down=4):
    """a seamless grid: every cell the same calm grey with a soft light from the top left, a narrow bright line, a thin halo"""
    s = 2
    n = size * s
    y, x = np.mgrid[0:n, 0:n] / n
    # hexagons stretched a hair so that whole cells fit the tile (across columns, down rows)
    u, v = x * across, y * down
    best = np.full((n, n), 9.0)
    second = best.copy()
    cx, cy = np.zeros((n, n)), np.zeros((n, n))
    h = 3 ** 0.5 / 2
    for i in range(-1, across + 2):
        for j in range(-1, down + 2):
            px, py = i + (0.5 if j % 2 else 0.0), j
            dx, dy = u - px, (v - py) * h
            d = np.hypot(dx, dy)
            near = d < best
            second = np.where(near, best, np.minimum(second, d))
            cx, cy = np.where(near, dx, cx), np.where(near, dy, cy)
            best = np.where(near, d, best)
    edge = second - best                                    # 0 on a line, grows into the cell
    line = np.clip(1 - (edge - 0.045) / 0.02, 0, 1)
    halo = np.exp(-(edge / 0.13) ** 2) * 0.30
    base = 0.50 + (-cx - cy) * 0.09
    grey = np.clip(base + halo, 0, 1)
    rgb = grey[..., None] * np.array([1.0, 0.99, 0.97]) * (1 - line[..., None]) + line[..., None] * np.array([1.0, 0.97, 0.86])
    Image.fromarray((rgb * 255).clip(0, 255).astype("uint8")).resize((size, size), Image.LANCZOS).save(os.path.join(OUT, "raid_shield.png"))
    print("SHIELD", flush=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    if "shield" in sys.argv:
        shield()
    else:
        shield()
        with cf.ThreadPoolExecutor(3) as ex:
            for k, f in [(k, ex.submit(one, k)) for k in ICONS] + [("nest", ex.submit(nest))]:
                try:
                    f.result()
                except Exception as e:  # noqa: BLE001
                    print("FAILED", k, str(e)[-300:], flush=True)
        import shutil
        shutil.copy(os.path.join(ROOT, "reviews", "astra-20261224", "trials", "chest_raid_cut.png"), os.path.join(OUT, "chest_raid.png"))
