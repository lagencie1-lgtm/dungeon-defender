"""Blind "which tower is this?" test (coordinator 2026-11-29, Astra's point 2 measure: "kids name tower and level from a
one-second, unlabelled phone view; target 90 % right"). Approximated with Codex: the fifteen in-game phone views of one
film (tower_rules' <Kind>_l<n>_phone.png and the tower's outline mask), each cut to the tower with the floating name
label removed, shuffled; with the fifteen concept paintings labelled by tower and level, the model says which painting
each cut-out is. Score: share of right tower, and of right tower AND level.
  python scripts/tower_name_test.py <rules dir> [model]     (model default gpt-6.1-terra; e.g. gpt-6-astra)
Out: printed, appended to reviews/towers/name_test.md."""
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


def cut(phone, mask, out):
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
    im = im.resize((im.width * 3, im.height * 3), Image.LANCZOS)
    im.save(out)


def main():
    rules = sys.argv[1]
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
