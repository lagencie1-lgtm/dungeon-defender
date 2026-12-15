"""Blind judge of headwear fitted on a blocky Roblox-style head (headwear_preview.py renders: front, side, back).
Calibration (coordinator 2026-12-14: the reviewer gives clearly fine pieces 9, so 9.5 is not a fair bar): every run
also judges 2 known-perfect pieces modelled on the same head (calhelm, calcrown), mixed in blind with the pieces.
A piece PASSES when its median over 5 runs is at least the calibration median AND the reviewer names no fit flaw for
it (the median run lists none). The old rule (median 9.5+, no run under 9) is still printed.
Run: python art/tripo/headwear_preview_judge.py <label> <Set>/<kind> [...]     renders and judges
     python art/tripo/headwear_preview_judge.py <label> --png <png> [...]       judges ready 3-view sheets"""
import json
import os
import random
import statistics
import subprocess
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pipeline as P  # noqa: E402

OUT = os.path.join(P.ROOT, "reviews", "gear_fit", "preview")
CENTRES = os.path.join(P.ROOT, "src", "shared", "HelmCentres.luau")
ASK = """A blocky Roblox-style toy hero's head wearing one piece of headwear (a helmet or a crown) from a friendly
fantasy game for 9-13 year olds played on phones: three views left to right (front, side, back). Judge ONLY how well
the headwear FITS the head, as a player would see it on a phone: centred, facing forward, the right size for the head,
sitting on it (not floating, not sunk too deep), a helmet covering the head with no head poking out through it except
the face opening, a crown seated level on the head. Score 0-10 (10 = fits like gear made for this head). Ignore the
art style, the colours and the background. List only real fit flaws; an empty list if the fit has none.
Answer in JSON only: {"fit": n, "flaws": ["short"]}"""


def render(piece, label):
    """piece: Set/kind (its game/final.fbx, fitted as HeroService does) or cal:calhelm / cal:calcrown"""
    os.makedirs(OUT, exist_ok=True)
    if piece.startswith("cal:"):
        fbx, key, kind, name = "-", "-", piece[4:], piece[4:]
    else:
        s, kind = piece.split("/")
        fbx = os.path.join(HERE, "sets", s, kind, "game", "final.fbx")
        key, name = f"gear_{kind}_{s.lower()}", f"{s}_{kind}_{label}"
    png = os.path.join(OUT, name + ".png")
    r = subprocess.run([P.BLENDER, "-b", "-P", os.path.join(HERE, "headwear_preview.py"), "--", fbx, CENTRES, key,
                        kind, png], capture_output=True, text=True)
    tiles = [l for l in r.stdout.splitlines() if l.startswith("TILES ")]
    if not tiles:
        raise SystemExit(r.stdout[-2000:] + r.stderr[-2000:])
    ims = [Image.open(t).convert("RGB") for t in tiles[0][6:].split(";")]
    sheet = Image.new("RGB", (sum(i.width for i in ims), ims[0].height))
    x = 0
    for i in ims:
        sheet.paste(i, (x, 0))
        x += i.width
    sheet.save(png)
    return png


def verdict(runs, cal_med):
    v = sorted(r.get("fit", 0) for r in runs)
    med = statistics.median(v)
    nflaws = statistics.median(len(r.get("flaws", [])) for r in runs)
    return dict(scores=v, median=med, flawless_median=nflaws == 0,
                passed=cal_med is not None and med >= cal_med and nflaws == 0,
                old_rule=med >= 9.5 and v[0] >= 9,
                flaws=sorted({f for r in runs for f in r.get("flaws", [])}))


if __name__ == "__main__":
    label, args = sys.argv[1], sys.argv[2:]
    pngs = args[1:] if args and args[0] == "--png" else [render(p, label) for p in args]
    cals = [render("cal:calhelm", label), render("cal:calcrown", label)]
    items = pngs + cals
    runs = {p: [] for p in items}
    model = None
    for _ in range(5):
        order = items[:]
        random.shuffle(order)   # (blind: the calibration pieces come in among the others, each judged alone)
        for p in order:
            model, text = P.codex_text(ASK, [p], P.JUDGE_MODEL)
            runs[p].append(P.parse_json(text))
    cal_scores = sorted(r.get("fit", 0) for c in cals for r in runs[c])
    cal_med = statistics.median(cal_scores)
    print("CALIBRATION", cal_scores, "median", cal_med, "model", model, flush=True)
    for c in cals:
        print("  cal", os.path.basename(c), verdict(runs[c], None)["flaws"][:6], flush=True)
    out = dict(label=label, model=model, calibration=dict(scores=cal_scores, median=cal_med,
               items={os.path.basename(c): verdict(runs[c], None) for c in cals}), pieces=[])
    for p in pngs:
        v = verdict(runs[p], cal_med)
        out["pieces"].append(dict(png=os.path.basename(p), **v))
        print("PREVIEW", os.path.basename(p), v["scores"], "med", v["median"], "cal", cal_med,
              "PASS" if v["passed"] else "fail", "| old rule", "pass" if v["old_rule"] else "fail", "|",
              "; ".join(v["flaws"])[:300], flush=True)
    json.dump(out, open(os.path.join(P.ROOT, "reviews", "gear_fit", label + ".json"), "w"), indent=1)
