"""Second half of the check: for every asset the blind rounds graded 6 or lower, Astra 6.3 sees the picture again with its
own flaws and says whether the asset can be made better WITHOUT a new Tripo model, how, and how far.
  python fixes.py        -> blind/fixes/*.json, fixes.json"""
import json
import os
import re
import sys
from concurrent.futures import ThreadPoolExecutor

import blind as B

LIMIT = 6.0
OUT = os.path.join(B.HERE, "blind", "fixes")
ASK = """You are the technical art director of a stylised, hand-painted Roblox tower defence game for 9-13 year olds, phones
first. An independent blind review graded the assets below 6 of 10 or lower. Decide for each one whether it can be made
clearly better WITHOUT generating a new 3D model with an AI model service. What the team can do:
- "repaint": render the existing mesh from many sides, have a painter repaint those pictures, project the paint back on the mesh
- "grade": change the existing texture's colours, contrast and light/dark separation; clean or sharpen it
- "bake": bake soft shade into the creases and light on the edges of the texture
- "mesh edit": in Blender: delete, move, thicken, smooth or add simple parts on the existing mesh
- "rebuild": build it new in Blender by script from simple stylised parts, then paint it (good for props, stones, wood, crystals; poor
  for faces, creatures and organic shapes)
- "game setting": another size, turn, material, light or glow in the game
- "new 2D picture": paint a flat icon or picture again
- "swap": use another good model or picture the game already has
- "none": only a new sculpt or generated model would really help
Be realistic, not kind: a repaint cannot repair a melted shape; colour grading of a good design rarely moves a grade by more than 1.
Name the ONE method that brings the most (and a second only if it is needed), exact steps in at most 2 sentences, the grade
you realistically expect after it (same 1-10 scale), and the effort: S (under an hour), M (some hours), L (a day or more).

{list}

Answer ONLY with JSON: {{"items": [{{"id": "...", "better": "yes"|"a little"|"no", "method": "...", "second": "..."|"", "steps": "...",
"expected": n, "effort": "S"|"M"|"L"}}]}}"""


def main():
    os.makedirs(OUT, exist_ok=True)
    scores = json.load(open(os.path.join(B.HERE, "scores.json")))
    man = json.load(open(B.MAN))

    def note(name, where):
        s = scores[name]
        flaws = list(dict.fromkeys(f for r in s["runs"] for f in r["flaws"]))
        return "- id \"%s\", %s: a %s; grade %.1f; flaws seen: %s" % (name, where, s["runs"][0]["seen"], s["mean"]["overall"], " | ".join(flaws))
    singles, jobs = [], []
    for c, v in man.items():
        names = [("icon " + n if v["group"] == "Icons" else n) for n in v["names"]]
        low = [(i, n) for i, n in enumerate(names) if n in scores and scores[n]["mean"]["overall"] <= LIMIT]
        if v["type"] == "model" and low:
            singles.append((c, names[0]))
        elif low:
            jobs.append(("sheet-" + c, "The attached sheet shows numbered assets; only these are asked about:\n" + "\n".join(
                note(n, "number %d on the sheet" % (i + 1)) for i, n in low), [os.path.join(B.IMG, c + ".png")]))
    singles.sort(key=lambda x: x[1])   # (families together: one method can serve several)
    for i in range(0, len(singles), 6):
        part = singles[i:i + 6]
        jobs.append(("models-%02d" % (i // 6), "\n".join(note(n, "picture %d" % (k + 1)) for k, (_, n) in enumerate(part)),
                     [os.path.join(B.IMG, c + ".png") for c, _ in part]))
    print(len(singles), "models,", len(jobs), "calls", flush=True)

    def one(j):
        for _ in range(2):
            try:
                return B.ask(os.path.join(OUT, j[0] + ".json"), ASK.format(list=j[1]), j[2])
            except (Exception, SystemExit) as e:  # noqa: BLE001
                print("failed", j[0], str(e)[:200], flush=True)
                if "LIMIT" in str(e):
                    return
    with ThreadPoolExecutor(4) as ex:
        list(ex.map(one, jobs))
    out = {}
    for f in os.listdir(OUT):
        for it in json.load(open(os.path.join(OUT, f)))["data"]["items"]:
            if it["id"] in scores:
                out[it["id"]] = dict(it, now=scores[it["id"]]["mean"]["overall"], group=scores[it["id"]]["group"])
    json.dump(out, open(os.path.join(B.HERE, "fixes.json"), "w"), indent=1)
    from collections import Counter
    print(len(out), Counter(v["better"] for v in out.values()), Counter(v["method"] for v in out.values()))
    for n, v in sorted(out.items(), key=lambda x: x[1]["now"] - x[1]["expected"]):
        print("%-34s %.1f -> %s %s %-12s %-10s %s" % (n, v["now"], v["expected"], v["effort"], v["method"], v["second"], v["steps"][:170]))


main()
