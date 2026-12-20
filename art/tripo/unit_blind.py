"""Blind old-vs-new sheets for the unit look fixes (unit_fix.py). Per look: the plain tower, then the old and the new
unit look in a random order as A and B, all from the same run camera on a phone frame (art/blender/mastery_phone.py,
the middle of a 1280 x 592 frame), and a 120 px wide thumbnail row (how small a defender is on a real phone).
The order is written to units_v2/<UnitId>/blind_key.json; score the sheet before opening the key.
  python art/tripo/unit_blind.py <UnitId> [look..]   -> units_v2/<UnitId>/blind_<look>.png
"""
import json
import os
import random
import re
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import unit_looks  # noqa: E402
import unit_review  # noqa: E402

OLD = [os.path.join(HERE, "units"), r"C:\Projekte\dungeon-defender-units\art\tripo\units"]   # (old kits with full paint)


def old_kit(unit, look):
    for base in OLD:
        p = os.path.join(base, unit, look, "game", "tripo.fbx")
        if os.path.exists(p[:-4] + "_paint.png"):
            return p
    return None


def height(unit, look):
    m = re.search(r"HEIGHT ([\d.]+)", open(os.path.join(HERE, "units_v2", unit, look, "log.md")).read())
    return unit_review.HEIGHT.get(look) or (float(m.group(1)) if m else __import__("skin_game").SPEC[look][0])


def main(unit, names):
    d = os.path.join(HERE, "units_v2", unit)
    work = os.path.join(d, "work")
    os.makedirs(work, exist_ok=True)
    keyp = os.path.join(d, "blind_key.json")
    key = json.load(open(keyp)) if os.path.exists(keyp) else {}
    try:
        font = ImageFont.truetype("arialbd.ttf", 26)
    except OSError:
        font = ImageFont.load_default()
    for look in names or unit_looks.LEVELS[unit_looks.BASE[unit]]:
        new = os.path.join(d, look, "game", "tripo.fbx")
        if not os.path.exists(new):
            print(look, "not built yet")
            continue
        h = height(unit, look)
        plain = unit_review.live_kit(look) or os.path.join(HERE, "ballista_l3", "game", "tower_ballista_l3.fbx")
        shots = {"plain": unit_review.phone(plain, h, os.path.join(work, f"{look}_plain.png")),
                 "old": unit_review.phone(old_kit(unit, look), h, os.path.join(work, f"{look}_old.png")),
                 "new": unit_review.phone(new, h, os.path.join(work, f"{look}_new.png"))}
        order = key.get(look) or random.sample(["old", "new"], 2)
        key[look] = order
        json.dump(key, open(keyp, "w"), indent=1)   # (at once: a later look's failure must not lose this order)
        CH, PW = 340, int(340 * 1280 / 592 * 0.55)
        im = Image.new("RGB", (10 + 3 * (PW + 10), CH + 60 + 150), (24, 22, 20))
        dr = ImageDraw.Draw(im)
        for i, (label, which) in enumerate([("plain tower", "plain"), ("A", order[0]), ("B", order[1])]):
            ph = Image.open(shots[which]).convert("RGB")
            w, hh = ph.size
            mid = ph.crop((int(w * 0.225), 0, int(w * 0.775), hh))
            im.paste(mid.resize((PW, CH)), (10 + i * (PW + 10), 50))
            # (phone size: the whole 1280-wide frame shown 400 px wide, the tower about as big as on a phone)
            small = ph.resize((400, int(400 * hh / w)), Image.LANCZOS)
            im.paste(small.crop((120, 0, 280, small.size[1])), (10 + i * (PW + 10), CH + 60))
            dr.text((10 + i * (PW + 10), 12), label, fill=(255, 225, 150), font=font)
        out = os.path.join(d, f"blind_{look}.png")
        im.save(out)
        print(out)
    json.dump(key, open(keyp, "w"), indent=1)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])
