"""Icons for the cycles (2026-12-25): the summoned units painted in the icons' own style instead of a photo of the model,
smaller rarity banners that leave the tower free, and every icon the same size in its square.
  python scripts/cycle_icons.py paint [names]   Codex paints what is missing in tools/redo/icons2
  python scripts/cycle_icons.py fit             writes art/cycles/icons/*.png (512 px) and prints what moved"""
import concurrent.futures as cf
import glob
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import redo_icons as I  # noqa: E402

RAW = os.path.join(ROOT, "tools", "redo", "icons2")
OUT = os.path.join(ROOT, "art", "cycles", "icons")
U = "art/icons/units/unit_%s.png"
SAME = "Same tower, same colours, same angle, but drawn with fewer and bigger shapes. "
UNITS = {
    "unit_blizzardcrystal": (U % "blizzardcrystal", "magenta", SAME + "A white stone tower with gold bands and a gold snowflake banner on a snowy round base. On top a crown of five tall clear ice crystals, cool saturated blue with bright edges, round one large glowing ice crystal. The ice is clearly blue, the snow clearly white, so that the parts can be told apart."),
    "unit_ironoakwall": (U % "ironoakwall", "green", "A barricade of oak logs seen almost from the front: three broad pointed posts with gold caps and gold bands, dark brown horizontal logs between them, one oversized round wooden shield with a gold rim, a gold boss and two gold oak leaves in the middle. No side wall, no log ends."),
    "unit_phoenixcannon": (U % "phoenixcannon", "green", SAME + "A round cream stone tower with three crimson cannon barrels with cream and gold rings, every muzzle has a bright yellow-orange glowing core with a dark rim. A golden phoenix head with a flame crest sits between the barrels, one crimson chimney behind."),
    "unit_piercerballista": (U % "piercerballista", "green", "A round fortress tower of midnight blue plates with broad gold edges and two red banners with a gold arrow. On top ONE oversized midnight blue ballista with gold fittings, a clear bow, a taut cream string and one large red and gold bolt that stands out clearly."),
    "unit_skybreakerobelisk": (U % "skybreakerobelisk", "green", SAME + "A tall violet stone obelisk with crimson ribs and cream bands, one clear gold lightning sign, two crimson rings round it. On top cream claws hold one large glowing pink orb with a few bright lightning arcs. A lilac stone base with a little moss."),
    "unit_starfallranger": (U % "starfallranger", "green", SAME + "A round lilac stone watchtower with a crimson shingle roof with cream ribs and a golden star on top. In the open top floor stands one small hooded archer in crimson with a drawn bow, clearly visible. Crimson and cream drapes, a little pink ivy."),
    "unit_tempestobelisk": (U % "tempestobelisk", "green", SAME + "A tall dark grey stone obelisk with broad gold ribs and bands, one large gold lightning sign, two gold rings round it. On top gold claws hold one large glowing turquoise orb with a few bright lightning arcs. A grey stone base with a little moss."),
    "unit_volleyranger": (U % "volleyranger", "magenta", SAME + "A round cream stone watchtower with a wide orange shingle roof with gold ribs and a green gem on top. In the open top floor stands one small archer in an orange hood with a drawn bow and three arrows on it, clearly visible. Orange drapes, a little green ivy, one wooden door."),
    "unit_winterheart": (U % "winterheart", "green", SAME + "A lilac stone tower with brown wood ribs, cream bands and a cream banner with a pink snowflake. On top a crown of five tall pink crystals round one large glowing pink crystal heart, which is the clear centre of the picture."),
    "banner_rare": ("art/models/unit_banner_rare_painted.png", "green", "ONLY ONE front view of the banner: a short hanging heraldic banner in bright sky blue with a broad silver edge and ONE large silver four-sided gem in the middle. It hangs from a short straight wooden bar with two silver ball ends. No pole, no stand, the cloth is broad and reaches a swallow tail at the bottom."),
    "banner_epic": ("art/models/unit_banner_epic_painted.png", "green", "ONLY ONE front view of the banner: a short hanging heraldic banner in rich violet with a broad silver edge and THREE silver four-sided gems in the middle, the middle one larger. It hangs from a short straight wooden bar with two silver ball ends. No pole, no stand, the cloth is broad and reaches a swallow tail at the bottom."),
}
PLAIN = {"keenranger": ("ranger", "rare"), "emberranger": ("ranger", "epic"), "blazecannon": ("flame", "rare"), "cindermortar": ("flame", "epic"),
         "glaciercrystal": ("frost", "rare"), "rimecrystal": ("frost", "epic"), "thunderobelisk": ("storm", "rare"), "staticobelisk": ("storm", "epic"),
         "longbowballista": ("ballista", "rare"), "siegeballista": ("ballista", "epic"), "stonebarricade": ("barricade", "rare"), "bramblebarricade": ("barricade", "epic")}
SIZE = 512


def paint(only):
    os.makedirs(RAW, exist_ok=True)
    I.OUT = RAW
    I.ICONS = {k: v for k, v in UNITS.items() if not only or k in only}
    with cf.ThreadPoolExecutor(4) as ex:
        for k, f in [(k, ex.submit(I.one, k)) for k in I.ICONS]:
            try:
                f.result()
            except Exception as e:  # noqa: BLE001
                print("FAILED", k, str(e)[-300:], flush=True)


def clean(im):
    """without loose crumbs (under 0.05 % of the icon and nearly unseen), cut to what is there"""
    import cv2
    a = np.asarray(im.convert("RGBA")).copy()
    on = (a[..., 3] > 24).astype("uint8")
    n, lab, stat, _ = cv2.connectedComponentsWithStats(on, connectivity=8)
    for i in range(1, n):
        if stat[i, 4] < 0.0005 * on.sum() or (a[..., 3][lab == i].max() < 90):
            a[lab == i] = 0
    a[a[..., 3] <= 6] = 0
    y, x = np.where(a[..., 3] > 24)
    return Image.fromarray(a[y.min():y.max() + 1, x.min():x.max() + 1])


def scale(im, k):
    # premultiplied, so that no dark or light line comes in at the edge
    a = np.asarray(im).astype("float32") / 255
    a[..., :3] *= a[..., 3:]
    w, h = max(1, round(im.width * k)), max(1, round(im.height * k))
    q = np.dstack([np.asarray(Image.fromarray(a[..., c], "F").resize((w, h), Image.LANCZOS)) for c in range(4)]).clip(0, 1)
    q[..., :3] = (q[..., :3] / np.maximum(q[..., 3:], 1e-4)).clip(0, 1)
    q[q[..., 3] < 0.004] = 0
    return Image.fromarray((q * 255 + .5).astype("uint8"))


def fit(im, side=0.94, weight=0.62):
    """the longest side fills 94 % of the square; a full block (a disc, a box) stops at 62 % of the area so that it does not look bigger than the rest"""
    im = clean(im)
    cover = (np.asarray(im)[..., 3] > 128).sum()
    k = min(side * SIZE / max(im.size), (weight * SIZE * SIZE / cover) ** 0.5)
    im = scale(im, k)
    out = Image.new("RGBA", (SIZE, SIZE))
    out.paste(im, ((SIZE - im.width) // 2, (SIZE - im.height) // 2))
    return out


def pole_banner(rarity):
    """the old icons' banner with its pole (blind check 2026-12-25: a banner without a pole, in a dark rim, looked pasted on): it stands
    free beside the obelisk, so it is cut out there"""
    import cv2
    a = np.asarray(Image.open(os.path.join(ROOT, U % ("thunderobelisk" if rarity == "rare" else "staticobelisk"))).convert("RGBA")).copy()
    n, lab, stat, _ = cv2.connectedComponentsWithStats((a[..., 3] > 0).astype("uint8"), connectivity=8)
    b = max((i for i in range(1, n) if stat[i, 0] > 200), key=lambda i: stat[i, 4])
    a[lab != b] = 0
    return clean(Image.fromarray(a))


def banner(tower, rarity):
    """the tower as big as the square allows, the banner a fifth smaller than before and at the edge, so that it leaves the weapon free"""
    t = clean(Image.open(os.path.join(ROOT, "art", "icons", f"tower_{tower}.png")))
    b = scale(pole_banner(rarity), 0.8)
    room = SIZE - 20 - b.width + {"flame": 104, "barricade": 112, "ballista": 84}.get(tower, 62)     # (how far the pole may stand before the tower's foot)
    t = scale(t, min(room / t.width, 488 / t.height))
    out = Image.new("RGBA", (SIZE, SIZE))
    out.paste(t, (10 + max(0, (room - t.width) // 2), SIZE - 12 - t.height))
    top = Image.new("RGBA", (SIZE, SIZE))
    top.paste(b, (SIZE - b.width - 10, SIZE - b.height - 12))
    return Image.alpha_composite(out, top)


def main_fit():
    os.makedirs(OUT, exist_ok=True)
    n = 0
    for p in sorted(glob.glob(os.path.join(ROOT, "art", "icons", "*.png"))):
        k = os.path.basename(p)[:-4]
        old = Image.open(p).convert("RGBA")
        new = fit(old)
        o, w = np.asarray(old.resize((SIZE, SIZE)))[..., 3] > 128, np.asarray(new)[..., 3] > 128
        grow = (w.sum() / o.sum()) ** 0.5
        if grow > 1.04 or k in ("item_sandals", "pet_voiddrake", "tower_storm"):
            new.save(os.path.join(OUT, k + ".png"))
            n += 1
            print("%-22s %+3.0f %%" % (k, grow * 100 - 100))
    for k in UNITS:
        p = os.path.join(RAW, k + ".png")
        if k.startswith("unit_") and os.path.exists(p):
            fit(Image.open(p)).save(os.path.join(OUT, k + ".png"))
            n += 1
    for u, (t, r) in PLAIN.items():
        banner(t, r).save(os.path.join(OUT, f"unit_{u}.png"))
        n += 1
    print(n, "icons in art/cycles/icons")


if __name__ == "__main__":
    if sys.argv[1] == "paint":
        paint(sys.argv[2:])
    else:
        main_fit()
