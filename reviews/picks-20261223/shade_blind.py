"""Blind A/B of the darker unit paints (unit_shade.py): the same shot of the same phone (UNIT_LOOKS device pass, Galaxy
A06) before and after, in a random order as A and B; Astra 6.3 picks per pair. Order and answers in shade_blind.json.
  python shade_blind.py <before folder> <after folder>
"""
import json
import os
import random
import re
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "art", "tripo"))
from pipeline import codex_text  # noqa: E402

PHONE = (1003, 613, 1677, 918)
PAIRS = {"StarfallRanger l3": ("UnitLooks1-L3", (270, 90, 400, 220), "the pink and white stone tower in the middle"),
         "WinterHeart l1": ("UnitLooks2-L1", (270, 110, 400, 220), "the pink and white frost tower in the middle"),
         "WinterHeart l3": ("UnitLooks2-L3", (270, 90, 400, 220), "the pink frost tower in the middle"),
         "AncientRootwall l1": ("UnitLooks3-L1", (360, 170, 460, 235), "the pale pink wooden wall at the bottom"),
         "AncientRootwall l3": ("UnitLooks3-L3", (360, 150, 460, 235), "the pink root wall at the bottom"),
         "IronoakWall l3": ("UnitLooks3-L3", (225, 125, 330, 230), "the brown and gold wall on the road")}
ASK = """Two shots of the same spot in a Roblox tower defence game for 9-13 year olds, on a small phone: A is the left
picture, B the right one. Look only at %s. On which one can a child better make out its shape, parts and colours (not
washed out by the light, not too dark, still bright and appealing)? Score each 0 to 10 and answer with JSON only:
{"A": n, "B": n, "better": "A" or "B" or "same", "why": "one sentence"}"""

out = {}
for name, (shot, box, what) in PAIRS.items():
    order = random.sample(["before", "after"], 2)
    folders = {"before": sys.argv[1], "after": sys.argv[2]}
    sheet = Image.new("RGB", (1640, 820), (40, 40, 40))
    for i, k in enumerate(order):
        t = Image.open(os.path.join(folders[k], shot + ".png")).convert("RGB").crop(PHONE).crop(box)
        f = min(800 / t.width, 800 / t.height)
        sheet.paste(t.resize((int(t.width * f), int(t.height * f)), Image.LANCZOS), (10 + i * 820, 10))
    path = os.path.join(HERE, "shade_" + name.replace(" ", "_") + ".png")
    sheet.save(path)
    model, text = codex_text(ASK % what, [path], "gpt-6.3-astra")
    a = json.loads(re.search(r"\{.*\}", text, re.S).group(0))
    out[name] = {"model": model, "before": a["AB"[order.index("before")]], "after": a["AB"[order.index("after")]],
                 "better": order["AB".index(a["better"])] if a["better"] in ("A", "B") else "same", "why": a["why"], "order": order}
    print(name, out[name], flush=True)
    json.dump(out, open(os.path.join(HERE, "shade_blind.json"), "w"), indent=1)
