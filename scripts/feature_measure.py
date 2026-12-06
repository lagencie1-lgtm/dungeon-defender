"""Defining-feature size and separation at the run camera, every tower and level (coordinator 2026-11-29, Astra's point 1:
"make each tower's defining feature big and separate, at least 12 px across at 720p, with 4 px gaps").
Builds each level in fast mode with HTD_FEATURES set (art/blender/feature_px.py draws it flat from the run camera at
8 turns, the feature groups in their own colours), then measures here:
  across   2 x the largest inscribed radius of the group's biggest visible blob, px at 720p; the 4th best of the 8
           turns, so the feature reads from at least half the directions (the camera sees a tower from any side)
  covered  the share of the group the rest of the tower hides, on those turns
  gap      nearest distance between two groups' visible pixels, px (0 = they touch or overlap); median of the turns
Gate: the smallest group's across >= 12 px, every gap >= 4 px. Ranger's archers are added in the game, not by the
builder, so its group is the roof (noted, still gated).
  python scripts/feature_measure.py [kind[:level] ...]    (default every tower and level; --report rewrites the .md only)
Out: tools/feat/<kind>_l<n>/ renders, reviews/towers/features.json and features.md; scripts/tower_rules.py adds the
fails to its own when features.json is there."""
import json
import os
import subprocess
import sys

import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLENDER = sorted(__import__("glob").glob(r"C:\Program Files\Blender Foundation\Blender 5.*\blender.exe"))[-1]
KINDS = ["ranger", "ballista", "storm", "flame", "frost"]
ACROSS, GAP = 12.0, 4.0


def measure_dir(d):
    key = json.load(open(os.path.join(d, "key.json")))
    names = sorted(key["colours"])
    turns = []
    for t in range(key["turns"]):
        full = cv2.cvtColor(cv2.imread(os.path.join(d, f"full_{t}.png")), cv2.COLOR_BGR2RGB).astype(int)
        alone = cv2.cvtColor(cv2.imread(os.path.join(d, f"alone_{t}.png")), cv2.COLOR_BGR2RGB).astype(int)
        res, masks = {"groups": {}, "gaps": {}}, {}
        for k in names:
            c = np.array([round(v * 255) for v in key["colours"][k]])
            m = (np.abs(full - c).sum(-1) < 40).astype(np.uint8)
            ma = (np.abs(alone - c).sum(-1) < 40)
            masks[k] = m
            across = 0.0
            if m.sum():
                n, lab, stats, _ = cv2.connectedComponentsWithStats(m)
                big = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
                across = 2 * float(cv2.distanceTransform((lab == big).astype(np.uint8), cv2.DIST_L2, 5).max())
            res["groups"][k] = {"across": round(across, 1), "covered": round(1 - m.sum() / max(1, ma.sum()), 3)}
        for i, a in enumerate(names):
            for b in names[i + 1:]:
                if masks[a].sum() and masks[b].sum():
                    dist = cv2.distanceTransform((1 - masks[a]).astype(np.uint8), cv2.DIST_L2, 5)
                    res["gaps"][f"{a}/{b}"] = round(float(dist[masks[b] > 0].min()), 1)
        turns.append(res)

    def med(vals):
        vals = sorted(vals)
        return vals[len(vals) // 2] if vals else None
    half = max(1, len(turns) // 2)

    def best_half(k):   # (a one-sided feature, like a rune on a face, must read from at least half the directions:
        # the 4th best of the 8 turns, and how much is hidden on those turns)
        rs = sorted(turns, key=lambda r: -r["groups"][k]["across"])[:half]
        return {"across": rs[-1]["groups"][k]["across"], "covered": med([r["groups"][k]["covered"] for r in rs])}
    out = {"groups": {k: best_half(k) for k in names},
           "gaps": {p: med([r["gaps"][p] for r in turns if p in r["gaps"]]) for p in {p for r in turns for p in r["gaps"]}}}
    fails = []
    for k, v in out["groups"].items():
        if v["across"] < ACROSS:
            fails.append(f"{k} {v['across']} px across (needs {ACROSS:.0f})")
    for p, v in out["gaps"].items():
        if v is not None and v < GAP:
            fails.append(f"{p} gap {v} px (needs {GAP:.0f})")
    out["fails"] = fails
    return out


def main():
    jobs = []
    for a in ([] if sys.argv[1:] == ["--report"] else sys.argv[1:] or KINDS):   # (--report: only rewrite features.md)
        kind, _, lv = a.partition(":")
        jobs += [(kind, int(lv))] if lv else [(kind, n) for n in (1, 2, 3)]
    path = os.path.join(ROOT, "reviews", "towers", "features.json")
    data = json.load(open(path)) if os.path.exists(path) else {}
    for kind, lv in jobs:
        d = os.path.join(ROOT, "tools", "feat", f"{kind}_l{lv}")
        env = dict(os.environ, HTD_FAST="1", HTD_FEATURES=d)
        r = subprocess.run([BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", f"tower_{kind}_detail.py"), "--",
                            os.path.join(ROOT, "tools", "feat", "x.fbx"), str(lv)], env=env, capture_output=True, text=True, errors="ignore")
        if "FEATURE RENDERS" not in r.stdout:
            print("NO RENDERS", kind, lv, (r.stdout + r.stderr)[-600:])
            continue
        data[f"{kind} {lv}"] = measure_dir(d)
        m = data[f"{kind} {lv}"]
        print(f"FEATURES {kind} {lv}", json.dumps(m["groups"]), json.dumps(m["gaps"]), "FAIL " + "; ".join(m["fails"]) if m["fails"] else "ok")
    json.dump(data, open(path, "w"), indent=1, sort_keys=True)
    lines = ["# Defining features at the run camera", "",
             "scripts/feature_measure.py: each level built and drawn flat from the run camera (32 degrees down, 20.5 studs,",
             "70 degree view, 1280 x 720) at 8 turns; across is the 4th best turn (reads from half the directions), gaps the median. Gate: every group at least 12 px across,",
             "every gap between groups at least 4 px. Ranger's group is its roof (its archers are added in the game).", "",
             "| level | group: px across (share hidden) | gaps px | result |", "|---|---|---|---|"]
    for k in sorted(data, key=lambda s: (KINDS.index(s.split()[0]), s)):
        m = data[k]
        g = ", ".join(f"{n}: {v['across']} ({round(100 * v['covered'])}%)" for n, v in sorted(m["groups"].items()))
        gp = ", ".join(f"{p}: {v}" for p, v in sorted(m["gaps"].items())) or "-"
        lines.append(f"| {k} | {g} | {gp} | {'FAIL: ' + '; '.join(m['fails']) if m['fails'] else 'ok'} |")
    nt = os.path.join(ROOT, "reviews", "towers", "name_test.json")
    if os.path.exists(nt):   # (the cold name test, scripts/tower_name_test.py --cold: targets 90 % tower, 80 % level)
        lines += ["", "## Cold name test", "", "Only the fifteen shuffled phone cut-outs (name labels removed) and the five tower names, no paintings;",
                  "at the phone's size and at half size. Targets: 90% right tower, 80% right tower and level.", "",
                  "| film, model | phone size: tower / level | half size: tower / level |", "|---|---|---|"]
        for k, v in sorted(json.load(open(nt)).items()):
            def cell(r):
                return f"{r['tower']}% / {r['level']}%" if r else "-"
            lines.append(f"| {k} | {cell(v.get('phone'))} | {cell(v.get('half'))} |")
    open(os.path.join(ROOT, "reviews", "towers", "features.md"), "w", encoding="utf-8").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
