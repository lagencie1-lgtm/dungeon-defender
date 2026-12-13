"""Blind judge: the archer with the new even bow (bow_grip.py, "grip") against the split archer as it was ("split"),
rest and drawn pose from the front, the side and 3/4, at phone size. 3 runs, A/B by coin flip.
Lemp 2026-12-13: "ranger is holding the bow on the curvey wood, this need to be fixed".
Run: python art/tripo/ranger_archer/grip_judge.py   (after bow_grip.py; writes grip_judge.json and the review sheet
reviews/models_20261213/ranger_archer_grip.png)"""
import json
import os
import random
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import pipeline as P  # noqa: E402

ID = "ranger_archer"
G = os.path.join(HERE, "game", "split")
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
VIEWS = [(p, v) for p in ("rest", "drawn") for v in ("front", "side", "34")]


CROP = (130, 40, 590, 680)   # (the whole archer, feet included: round 1's square crop cut off his resting hand)


def strip(tag, cell=170):
    """One picture of the six views at phone size (each cell about what the archer fills on a phone in a run)."""
    ch = int(cell * (CROP[3] - CROP[1]) / (CROP[2] - CROP[0]))
    im = Image.new("RGB", (cell * 3, ch * 2), (190, 190, 190))
    for i, (p, v) in enumerate(VIEWS):
        x = Image.open(os.path.join(G, f"{tag}_{p}_{v}.png")).convert("RGB").crop(CROP)
        im.paste(x.resize((cell, ch), Image.LANCZOS), ((i % 3) * cell, (i // 3) * ch))
    return im


ASK = """Two versions of the same 3D archer for the Ranger tower of a friendly tower defence game for 9-13 year olds,
seen at phone size. Each picture: top row at rest, bottom row in the pose the game moves him into on every shot (bow
arm raised, string pulled back); front, side and three-quarter views. Picture 1 is version A, picture 2 version B.
Judge how each holds the bow, as a 9-13 year old on a phone would see it. Score each 1-10:
grip: the bow hand is closed around the bow's straight MIDDLE grip, with the curved limbs going away above and below
the hand (not holding a curved limb), at rest and drawn;
draw: the drawn pose reads as an archer drawing a bow, the string pulled to the string hand;
clean: no holes, floating or torn pieces, nothing through the body;
look: it looks good and fits the cartoon style.
Answer in JSON only: {"A": {"grip": n, "draw": n, "clean": n, "look": n}, "B": {...}, "better": "A" or "B",
"flaws_A": ["short"], "flaws_B": ["short"]}"""

NEW, OLD = os.environ.get("NEW", "grip"), os.environ.get("OLD", "split")
new, old = strip(NEW), strip(OLD)
tmp = os.path.join(HERE, "_judge")
os.makedirs(tmp, exist_ok=True)
runs = []
rng = random.Random(20261213)
for k in range(3):
    flip = rng.random() < 0.5
    a, b = (new, old) if flip else (old, new)
    pa, pb = os.path.join(tmp, f"r{k}_A.png"), os.path.join(tmp, f"r{k}_B.png")
    a.save(pa)
    b.save(pb)
    m, text = P.codex_text(ASK, [pa, pb], P.JUDGE_MODEL)
    j = P.parse_json(text)
    sn, so = (j["A"], j["B"]) if flip else (j["B"], j["A"])
    better = ("new" if j["better"] == "A" else "old") if flip else ("new" if j["better"] == "B" else "old")
    runs.append(dict(model=m, new=sn, old=so, better=better, flaws_new=j["flaws_A" if flip else "flaws_B"],
                     flaws_old=j["flaws_B" if flip else "flaws_A"]))
    print("RUN", k, json.dumps(runs[-1]))
tot = {w: round(sum(sum(r[w].values()) for r in runs) / len(runs), 1) for w in ("new", "old")}
grip = {w: round(sum(r[w]["grip"] for r in runs) / len(runs), 1) for w in ("new", "old")}
wins = sum(r["better"] == "new" for r in runs)
out = dict(runs=runs, total_of_40=tot, grip_of_10=grip, new_wins=wins, keep=tot["new"] > tot["old"] and wins >= 2)
json.dump(dict(new=NEW, old=OLD, **out), open(os.path.join(HERE, f"grip_judge_{NEW}_vs_{OLD}.json"), "w"), indent=1)
P.log(ID, f"grip judge {NEW} vs {OLD} [{runs[0]['model']}]: new {tot['new']} vs old {tot['old']} of 40, grip {grip}, new wins {wins}/3")
print("RESULT", json.dumps(out))

# the review sheet: old row, new row, labelled
cell = 300
ch = int(cell * (CROP[3] - CROP[1]) / (CROP[2] - CROP[0]))
sheet = Image.new("RGB", (cell * 6, 40 + 2 * (ch + 30)), "white")
d = ImageDraw.Draw(sheet)
d.text((8, 10), "Ranger archer bow grip: blind judge %s/40 (new) vs %s/40 (before), grip %s vs %s of 10, new wins %d/3"
       % (tot["new"], tot["old"], grip["new"], grip["old"], wins), fill="black")
for r, (tag, name) in enumerate(((OLD, os.environ.get("OLD_NAME", "before: hand on the curved limb")), (NEW, os.environ.get("NEW_NAME", "new: even bow, hand on the middle grip, string to the hand")))):
    y = 40 + r * (ch + 30)
    d.text((8, y + 4), name, fill="black")
    for i, (p, v) in enumerate(VIEWS):
        x = Image.open(os.path.join(G, f"{tag}_{p}_{v}.png")).convert("RGB").crop(CROP)
        sheet.paste(x.resize((cell, ch), Image.LANCZOS), (i * cell, y + 26))
        if r == 0:
            d.text((i * cell + 8, y + 30), f"{p} {v}", fill="black")
out_dir = os.path.join(ROOT, "reviews", "models_20261213")
os.makedirs(out_dir, exist_ok=True)
SHEET = os.environ.get("SHEET", "ranger_archer_grip.png")
sheet.save(os.path.join(out_dir, SHEET))
print("SHEET", os.path.join(out_dir, SHEET))
