"""Icons for the 24 summoned units (Lemp 2026-12-23): Legendary and Mythic from the render of their own 3D model
(art/tripo/units/<Unit>/<look>/final_phone360.png), Rare and Epic as they stand in the game: their defender's painted
icon with the rarity's banner beside it. Writes art/icons/units/unit_<id>.png (512 px, clear background).
Run:  python art/unit_icons.py [contact_sheet.jpg]
"""
import glob
import os
import sys

from PIL import Image, ImageEnhance

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "icons", "units")
SIZE, EDGE = 512, 12
PLAIN = {"KeenRanger": ("ranger", "rare"), "EmberRanger": ("ranger", "epic"), "BlazeCannon": ("flame", "rare"),
         "CinderMortar": ("flame", "epic"), "GlacierCrystal": ("frost", "rare"), "RimeCrystal": ("frost", "epic"),
         "ThunderObelisk": ("storm", "rare"), "StaticObelisk": ("storm", "epic"), "LongbowBallista": ("ballista", "rare"),
         "SiegeBallista": ("ballista", "epic"), "StoneBarricade": ("barricade", "rare"), "BrambleBarricade": ("barricade", "epic")}


def solid(im):
    """cut to what is there (faint shadow pixels do not count)"""
    return im.crop(im.getchannel("A").point(lambda a: 255 if a > 24 else 0).getbbox())


def fit(im, w, h):
    k = min(w / im.width, h / im.height)
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)


def centred(im):
    im = fit(solid(im), SIZE - 2 * EDGE, SIZE - 2 * EDGE)
    out = Image.new("RGBA", (SIZE, SIZE))
    out.alpha_composite(im, ((SIZE - im.width) // 2, (SIZE - im.height) // 2))
    return out


def own_model(unit):
    looks = sorted(glob.glob(os.path.join(HERE, "tripo", "units", unit, "*", "final_phone360.png")))
    pick = [p for p in looks if "_l3" in p] or [p for p in looks if "_l2" in p] or looks
    im = Image.open(pick[0]).convert("RGBA")
    a = im.getchannel("A")
    rgb = ImageEnhance.Contrast(ImageEnhance.Color(im.convert("RGB")).enhance(1.25)).enhance(1.12)
    rgb.putalpha(a)
    return centred(rgb)


def with_banner(base, rarity):
    icon = fit(solid(Image.open(os.path.join(HERE, "icons", f"tower_{base}.png")).convert("RGBA")), 440, 488)
    sheet = Image.open(os.path.join(HERE, "models", f"unit_banner_{rarity}_painted.png")).convert("RGB")
    front = sheet.crop((0, 0, sheet.width // 2, sheet.height // 2)).convert("RGBA")
    # its white ground, from the corners inwards (the banner's own white diamond stays)
    from PIL import ImageDraw
    mark = front.convert("RGB")
    for c in ((0, 0), (mark.width - 1, 0), (0, mark.height - 1), (mark.width - 1, mark.height - 1)):
        ImageDraw.floodfill(mark, c, (255, 0, 255), thresh=40)
    alpha = Image.new("L", mark.size, 255)
    alpha.putdata([0 if p == (255, 0, 255) else 255 for p in mark.getdata()])
    front.putalpha(alpha)
    banner = fit(solid(front), 300, 300)
    out = Image.new("RGBA", (SIZE, SIZE))
    out.alpha_composite(icon, (EDGE, (SIZE - icon.height) // 2))
    out.alpha_composite(banner, (SIZE - banner.width - 4, SIZE - banner.height - EDGE))
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    done = {u: with_banner(*b) for u, b in PLAIN.items()}
    for d in sorted(glob.glob(os.path.join(HERE, "tripo", "units", "*", ""))):
        unit = os.path.basename(os.path.dirname(d))
        if unit[0].isupper() and glob.glob(os.path.join(d, "*", "final_phone360.png")):
            done[unit] = own_model(unit)
    for unit, im in done.items():
        im.save(os.path.join(OUT, f"unit_{unit.lower()}.png"))
    print(len(done), "icons")
    if len(sys.argv) > 1:
        sheet = Image.new("RGB", (12 * 160, 2 * 230), (58, 44, 52))
        for i, (unit, im) in enumerate(done.items()):
            x, y = i % 12 * 160, i // 12 * 230
            for s, dx, dy in ((150, 5, 5), (48, 5, 165)):
                t = im.resize((s, s), Image.LANCZOS)
                sheet.paste(t, (x + dx, y + dy), t)
        sheet.save(sys.argv[1])


main()
