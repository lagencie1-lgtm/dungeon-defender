"""Blind judge of the armour's BACK against its front (2026-12-14, Lemp on the back views: "the front looks very nice
but the back looks like just a square in the same colour"). Per set, a sheet of the 5 avatars (rows) x the front body,
the back and the close back views (columns) from a sets film; Codex (the project's judge model) scores whether the back
looks as designed and detailed as the front. Calibration: the plain backs (Brambleguard and Lanternwood before their
back repaint, film fit58), shuffled in blind among the sets. A set passes a round with a median of 9+ over 5 runs and
more than the calibration's median.

Run: python art/tripo/back_judge.py <film> "<label>" [Set ...]   -> reviews/gear_fit/back_cycles.md, "<label>".json
"""
import json
import os
import random
import re
import statistics
import sys
import time

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gear_fit_judge as J  # noqa: E402
import pipeline as P  # noqa: E402

SETS = ["Brambleguard", "Cinderforge", "Hearthwatch", "Lanternwood", "Moonstone", "Riftkeeper", "Rimewarden", "Suncrest"]
CALIBRATION = ("fit58-phonehq", ["Brambleguard", "Lanternwood"])
COLS = ("body", "back", "backclose")
ASK = """Pictures of a Roblox hero character wearing one set of fantasy armour, for a friendly game played by 9-13 year
olds on phones. Each row is a different player avatar; the columns are: the body from the FRONT, from BEHIND, and
close BEHIND the shoulders.
Judge ONLY the BACK of the armour as a player would see it on a phone (the chest piece from behind, the shoulder pads
and the arm guards from behind), using the front column as the reference for what this armour looks like:
- does the back look as designed and detailed as the front: real armour design such as panels, seams, straps,
  buckles, trims, plate edges or an emblem, in the same style and quality as the front;
- or does it look like a plain flat area, a smeared surface or a plain block in one colour;
- does any of the player's own shirt or body show through gaps between the pieces at the back.
Score 0-10 (10 = the back is as designed and finished as the front on every avatar; 5 = plain or unfinished from
behind; 0 = no design at all from behind). Ignore the art style itself, the colours and the background. List only
real flaws of the back; an empty list if it has none.
Answer in JSON only: {"back": n, "flaws": ["short"]}"""


def sheet(film, s):
    """the set's front/back/close back columns from the fit judge's sheet of all views"""
    full = J.sheets(film, [s])[s]
    im = Image.open(full)
    views = [v for v in ("full", "close", "face", "side", "body", "back", "backclose", "arms", "attack")]
    # (gear_fit_judge.sheets: only the views the film has, in that order; fit58 on have all nine)
    cw, ch = 260, 214
    n = im.size[0] // cw
    have = views[:n] if n == len(views) else [v for v in views if v != "backclose"][:n]
    rows = im.size[1] // ch
    out = Image.new("RGB", (cw * len(COLS), ch * rows), (200, 200, 200))
    for c, v in enumerate(COLS):
        if v in have:
            k = have.index(v)
            out.paste(im.crop((k * cw, 0, (k + 1) * cw, ch * rows)), (c * cw, 0))
    path = os.path.join(J.OUT, f"{film}_{s}_back.png")
    out.save(path)
    return path


def ask(path):
    for tries in range(3):
        m, text = P.codex_text(ASK, [path], P.JUDGE_MODEL)
        try:
            j = P.parse_json(text)
            j["model"] = m
            return j
        except ValueError:
            if tries == 2:
                raise


if __name__ == "__main__":
    film, label, wanted = sys.argv[1], sys.argv[2], sys.argv[3:] or SETS
    items = [(s, sheet(film, s)) for s in wanted]
    items += [("Calibration " + s, sheet(CALIBRATION[0], s)) for s in CALIBRATION[1]]
    res = {k: [] for k, _ in items}
    for _ in range(5):   # (blind: the calibration sheets come in among the sets, in a new order each run)
        random.shuffle(items)
        for k, p in items:
            res[k].append(ask(p))
    cal = [r["back"] for k in res if k.startswith("Calibration") for r in res[k] if r.get("back") is not None]
    cal_med = statistics.median(cal) if cal else 0
    lines = [f"\n## {label} ({film}, {time.strftime('%Y-%m-%d %H:%M')}, judge {P.JUDGE_MODEL})\n",
             f"Calibration (the plain backs, {CALIBRATION[0]}): {sorted(cal)} median {cal_med}\n",
             "| set | back scores | median | verdict | flaws |", "|---|---|---|---|---|"]
    for k in [k for k, _ in items if not k.startswith("Calibration")]:
        v = sorted(r["back"] for r in res[k] if r.get("back") is not None)
        med = statistics.median(v) if v else 0
        ok = med >= 9 and med > cal_med
        flaws = "; ".join(sorted({f for r in res[k] for f in r.get("flaws", [])}))[:300]
        lines.append(f"| {k} | {v} | {med} | {'PASS' if ok else 'fail'} | {flaws} |")
        print("BACK", k, v, "median", med, "PASS" if ok else "fail", flush=True)
    print("CALIBRATION", sorted(cal), "median", cal_med)
    with open(os.path.join(J.OUT, "back_cycles.md"), "a", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    json.dump(res, open(os.path.join(J.OUT, re.sub(r'[<>:"/\\|?*]', "_", label) + ".json"), "w"), indent=1)
