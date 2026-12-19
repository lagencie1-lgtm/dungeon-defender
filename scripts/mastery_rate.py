"""Per-part rating of the tower mastery banners (the towers' scripts/tower_rate.py for one prop): Codex (Astra by
default, MASTERY_MODEL to change it), as an outside art director, gets the banner's target painting, its 16-frame
turntable and the phone view beside a level 1 Ranger, and scores each part 1-10 plus the whole; RUNS fresh calls per
banner, the table shows the mean and half the spread. Out: reviews/mastery/scores.md
  python scripts/mastery_rate.py [veteran champion]"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from tower_judge import codex  # noqa: E402

PARTS = ["pole, spike and foot", "cap (and finial)", "crossbar, plate and rope loops", "cloth shape (torn foot / swallowtail)",
         "emblem (star and chevron)", "wear or gold trim (what makes the tier)"]
RUNS = int(os.environ.get("MASTERY_RUNS", "3"))
MODEL = os.environ.get("MASTERY_MODEL", "gpt-6.3-astra")

PROMPT = """You are a harsh, independent art director for stylised fantasy tower defence games (Kingdom Rush,
hand-painted Roblox games). The asset is a small {tier} banner a player earns for a tower type: it is planted on the
corner of every such tower's plinth. Picture 1 is the concept painting. Picture 2 is a turntable of our 3D model (16
views around it, then a top view). Picture 3 is a phone-size game view: the banner planted beside a level 1 Ranger
tower, seen from the run camera (look only at the banner, and whether it reads and stays out of the tower's way).
Score each part 1-10 for how well the model matches the painting and reads at phone size:
{parts}
Then score the whole banner 1-10. Answer ONLY with JSON like {{"parts": {{"<part>": n, ...}}, "whole": n,
"weakest": "<one sentence: the biggest flaw and its fix>"}}."""


def stat(vals):
    vals = [float(v) for v in vals if isinstance(v, (int, float))]
    if not vals:
        return "?"
    mean = sum(vals) / len(vals)
    return f"{mean:.1f} ±{(max(vals) - min(vals)) / 2:.1f}" if len(vals) > 1 else f"{mean:.1f}"


def main():
    tiers = sys.argv[1:] or ["veteran", "champion"]
    rows = ["| banner | " + " | ".join(PARTS) + " | whole | weakest (first run) |", "|" + "---|" * (len(PARTS) + 3)]
    for tier in tiers:
        imgs = [os.path.join(ROOT, "art", "ref3d", f"mastery_{tier}.png"),
                os.path.join(ROOT, "reviews", "mastery", tier, "turntable16.png"),
                os.path.join(ROOT, "reviews", "mastery", tier, "phone_ranger_l1.png")]
        imgs = [p for p in imgs if os.path.exists(p)]
        runs = []
        for _ in range(RUNS):
            try:
                who, ans = codex(PROMPT.format(tier=tier, parts="\n".join("- " + p for p in PARTS)), imgs, model=MODEL)
            except RuntimeError as e:
                print("no answer:", e)
                continue
            m = re.search(r"\{.*\}", ans, re.S)
            try:
                runs.append(json.loads(m.group(0)))
            except Exception:
                continue
        if not runs:
            rows.append(f"| {tier} | (no score) |")
            continue
        sc = [stat([(d.get("parts") or {}).get(p) for d in runs]) for p in PARTS]
        whole = stat([d.get("whole") for d in runs])
        rows.append(f"| {tier} | " + " | ".join(sc) + f" | {whole} | {runs[0].get('weakest', '')} |")
        print(tier, sc, whole, f"({len(runs)} runs, {MODEL})", flush=True)
        for d in runs:
            print("  weakest:", d.get("weakest"))
    out = os.path.join(ROOT, "reviews", "mastery", "scores.md")
    with open(out, "a", encoding="utf-8") as f:
        f.write(f"\n## Per part ({MODEL}, mean of {RUNS} fresh calls ± half the spread)\n\n" + "\n".join(rows) + "\n")
    print(out)


if __name__ == "__main__":
    main()
