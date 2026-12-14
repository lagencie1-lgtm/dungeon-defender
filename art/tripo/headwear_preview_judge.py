"""Blind judge of headwear fitted on a blocky Roblox-style head (headwear_preview.py renders: front, side, back).
5 runs per piece, median; pass = median 9.5+ and no run under 9 (cycle 8 rule). Not told which version it sees.
Run: python art/tripo/headwear_preview_judge.py <label> <png> [<png> ...]   (each png: one piece's 3 views)"""
import json
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pipeline as P  # noqa: E402

ASK = """A blocky Roblox-style toy hero's head wearing one piece of headwear (a helmet or a crown) from a friendly
fantasy game for 9-13 year olds played on phones: three views left to right (front, side, back). Judge ONLY how well
the headwear FITS the head, as a player would see it on a phone: centred, facing forward, the right size for the head,
sitting on it (not floating, not sunk too deep), a helmet covering the head with no head poking out through it except
the face opening, a crown seated level on the head. Score 0-10 (10 = fits like gear made for this head). Ignore the
art style, the colours and the background. Answer in JSON only: {"fit": n, "flaws": ["short"]}"""

label, pngs = sys.argv[1], sys.argv[2:]
out = []
for png in pngs:
    runs = []
    for _ in range(5):
        m, text = P.codex_text(ASK, [png], P.JUDGE_MODEL)
        j = P.parse_json(text)
        runs.append(j)
    v = sorted(r.get("fit", 0) for r in runs)
    med = v[2]
    ok = med >= 9.5 and v[0] >= 9
    flaws = sorted({f for r in runs for f in r.get("flaws", [])})
    out.append(dict(png=os.path.basename(png), scores=v, median=med, passed=ok, flaws=flaws, model=m))
    print("PREVIEW", os.path.basename(png), v, "med", med, "PASS" if ok else "fail", "|", "; ".join(flaws)[:300], flush=True)
json.dump(out, open(os.path.join(P.ROOT, "reviews", "gear_fit", label + ".json"), "w"), indent=1)
