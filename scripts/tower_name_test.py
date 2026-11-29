"""Blind "which tower is this?" test (coordinator 2026-11-29, Astra's point 2 measure: "kids name tower and level from a
one-second, unlabelled phone view; target 90 % right"). Approximated with Codex: the fifteen in-game phone views of one
film (tower_rules' <Kind>_l<n>_phone.png and the tower's outline mask), each cut to the tower with the floating name
label removed, shuffled; with the fifteen concept paintings labelled by tower and level, the model says which painting
each cut-out is. Score: share of right tower, and of right tower AND level.
  python scripts/tower_name_test.py <rules dir> [model]     (model default gpt-6.1-terra; e.g. gpt-6-astra)
Out: printed, appended to reviews/towers/name_test.md.
Cold test (coordinator 2026-11-29: "the painting match is too easy"): --cold gives the model only the fifteen shuffled
cut-outs and the five tower names with "level 1/2/3", no paintings, at the phone's own size and at half size (a small
phone); targets 90 % right tower, 80 % right level. The scores also go to reviews/towers/name_test.json, which
scripts/feature_measure.py shows in features.md.
  python scripts/tower_name_test.py <rules dir> [model] --cold"""
import json
import os
import random
import re
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from tower_judge import codex  # noqa: E402

KINDS = {"Ranger": ("ranger", "Ranger (archer tower)"), "Ballista": ("ballista", "Ballista"), "StormObelisk": ("storm", "Storm Obelisk"),
         "FlameCannon": ("flame", "Flame Cannon"), "FrostCrystal": ("frost", "Frost Crystal")}

PROMPT = """This is a recognition test for a tower defence game played on a phone. The first {n} pictures are the
concept paintings of the towers, in this order:
{refs}
The next {n} pictures are small in-game phone cut-outs, in this order: {crops}. Each cut-out is one of the paintings'
towers at one level (each tower and level appears exactly once). Like a kid glancing at the screen for one second, say
which painting each cut-out shows. Answer ONLY with JSON: {{"C1": "P3", "C2": "P11", ...}} for all {n} cut-outs."""


COLD_PROMPT = """This is a recognition test for a tower defence game played on a phone. The game has five towers:
Ranger (an archer tower), Ballista (big crossbows), Storm Obelisk (lightning), Flame Cannon (fire cannons) and Frost
Crystal (ice crystals), each at level 1, 2 or 3 (higher levels are bigger and grander). The {n} pictures are small
in-game phone cut-outs, in this order: {crops}. Like a kid glancing at the screen for one second, name the tower and its
level for each. Answer ONLY with JSON: {{"C1": ["Ballista", 2], "C2": ["Frost Crystal", 1], ...}} for all {n}."""
COLD_NAMES = {"ranger": "Ranger", "ballista": "Ballista", "storm obelisk": "StormObelisk", "flame cannon": "FlameCannon", "frost crystal": "FrostCrystal"}


def cut(phone, mask, out, scale=3.0):
    img = np.asarray(Image.open(phone).convert("RGB")).copy()
    m = np.asarray(Image.open(mask).convert("L")) > 127
    ys, xs = np.where(m)
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    pad = max(4, (x1 - x0) // 6)
    Y0, Y1 = max(0, y0 - 2), min(img.shape[0], y1 + pad)
    X0, X1 = max(0, x0 - pad), min(img.shape[1], x1 + pad)
    crop = img[Y0:Y1, X0:X1]
    # (the name label floats just above the tower: nothing above the tower's top is kept)
    im = Image.fromarray(crop)
    im = im.resize((max(8, round(im.width * scale)), max(8, round(im.height * scale))), Image.LANCZOS)
    im.save(out)


def cold(rules, model):
    levels = [(k, lv) for k in KINDS for lv in (1, 2, 3)]
    results = {}
    for size, scale in (("phone", 1.0), ("half", 0.5)):
        work = os.path.join(rules, f"name_cold_{size}")
        os.makedirs(work, exist_ok=True)
        order = levels[:]
        random.shuffle(order)
        crops = []
        for i, (k, lv) in enumerate(order):
            f = os.path.join(work, f"C{i + 1}.png")
            cut(os.path.join(rules, f"{k}_l{lv}_phone.png"), os.path.join(rules, f"{k}_l{lv}_mask.png"), f, scale)
            crops.append(f)
        who, ans = codex(COLD_PROMPT.format(n=len(order), crops=", ".join(f"C{i + 1}" for i in range(len(order)))), crops, model=model)
        picks = json.loads(re.search(r"\{.*\}", ans, re.S).group(0))
        kind_ok = level_ok = 0
        rows = []
        for i, (k, lv) in enumerate(order):
            p = picks.get(f"C{i + 1}") or ["?", 0]
            gk = COLD_NAMES.get(str(p[0]).strip().lower().replace(" (an archer tower)", ""), "?")
            gl = int(p[1]) if len(p) > 1 and str(p[1]).isdigit() else 0
            kind_ok += gk == k
            level_ok += gk == k and gl == lv
            rows.append(f"| {KINDS[k][1]} {lv} | {p[0]} {p[1] if len(p) > 1 else ''} | {'yes' if gk == k else 'no'} | {'yes' if gk == k and gl == lv else 'no'} |")
        n = len(order)
        results[size] = {"tower": round(100 * kind_ok / n), "level": round(100 * level_ok / n), "model": who}
        text = (f"## cold, {size} size: {os.path.basename(rules.rstrip('/'))} ({who})\n\nright tower {kind_ok}/{n} "
                f"({100 * kind_ok / n:.0f}%, target 90%), right tower and level {level_ok}/{n} ({100 * level_ok / n:.0f}%, target 80%)\n\n"
                "| shown | named | tower | level |\n|---|---|---|---|\n" + "\n".join(rows) + "\n")
        print(text)
        with open(os.path.join(ROOT, "reviews", "towers", "name_test.md"), "a", encoding="utf-8") as f:
            f.write(text + "\n")
    jp = os.path.join(ROOT, "reviews", "towers", "name_test.json")
    data = json.load(open(jp)) if os.path.exists(jp) else {}
    data[f"{os.path.basename(rules.rstrip('/'))} {model}"] = results
    json.dump(data, open(jp, "w"), indent=1, sort_keys=True)


def main():
    rules = sys.argv[1]
    if "--cold" in sys.argv:
        args = [a for a in sys.argv[1:] if a != "--cold"]
        return cold(args[0], args[1] if len(args) > 1 else "gpt-6.1-terra")
    model = sys.argv[2] if len(sys.argv) > 2 else "gpt-6.1-terra"
    work = os.path.join(rules, "name_test")
    os.makedirs(work, exist_ok=True)
    levels = [(k, lv) for k in KINDS for lv in (1, 2, 3)]
    refs = [os.path.join(ROOT, "art", "ref3d", f"tower_{KINDS[k][0]}_l{lv}.png") for k, lv in levels]
    order = levels[:]
    random.shuffle(order)
    crops = []
    for i, (k, lv) in enumerate(order):
        f = os.path.join(work, f"C{i + 1}.png")
        cut(os.path.join(rules, f"{k}_l{lv}_phone.png"), os.path.join(rules, f"{k}_l{lv}_mask.png"), f)
        crops.append(f)
    ref_text = "\n".join(f"P{i + 1}: {KINDS[k][1]}, level {lv}" for i, (k, lv) in enumerate(levels))
    who, ans = codex(PROMPT.format(n=len(levels), refs=ref_text, crops=", ".join(f"C{i + 1}" for i in range(len(order)))),
                     refs + crops, model=model)
    picks = json.loads(re.search(r"\{.*\}", ans, re.S).group(0))
    right_kind = right_both = 0
    rows = []
    for i, (k, lv) in enumerate(order):
        p = picks.get(f"C{i + 1}", "")
        j = int(p[1:]) - 1 if re.fullmatch(r"P\d+", p or "") else -1
        gk, gl = levels[j] if 0 <= j < len(levels) else ("?", 0)
        right_kind += gk == k
        right_both += gk == k and gl == lv
        rows.append(f"| {KINDS[k][1]} {lv} | {KINDS[gk][1] + ' ' + str(gl) if gk in KINDS else '?'} | {'yes' if gk == k else 'no'} |")
    n = len(order)
    text = (f"## {os.path.basename(rules.rstrip('/'))} ({who})\n\nright tower {right_kind}/{n} ({100 * right_kind / n:.0f}%), right tower and level "
            f"{right_both}/{n} ({100 * right_both / n:.0f}%); target 90%\n\n| shown | named | tower right |\n|---|---|---|\n" + "\n".join(rows) + "\n")
    print(text)
    with open(os.path.join(ROOT, "reviews", "towers", "name_test.md"), "a", encoding="utf-8") as f:
        f.write(text + "\n")


if __name__ == "__main__":
    main()
