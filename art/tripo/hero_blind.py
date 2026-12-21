"""Blind check of a new concept painting BEFORE Tripo builds it (Lemp 2026-12-20: "check the picture with blind
Astra before"). The picture judge (pipeline.JUDGE_MODEL, gpt-6.3-astra) sees the old and the new painting of a look
as A and B in a random order, each large and as a 96 px phone thumbnail. It is not told what the defender is nor
which one is new: it names what it sees, scores both and picks one. 3 runs, the order is drawn again each run.
  python art/tripo/hero_blind.py <old folder> <id..>     old folder holds <id>/hero.png of the look before
Writes art/tripo/<id>/hero_blind.json and a log line. A new painting passes when it wins at least 2 of 3 runs and
its guesses name the defender's job; otherwise repaint it before spending Tripo credits.
"""
import json
import os
import random
import statistics
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pipeline  # noqa: E402

KEYS = ("read", "silhouette", "colour", "style")
PROMPT = """You are a harsh, independent art director for stylised fantasy games (hand-painted Roblox games for
9-13 year olds, played on phones). Pictures 1 and 2, labelled A and B, are two concept paintings for the same
defender of a tower defence game (a building or machine the player places beside the road). Each shows the painting
large and, in the corner, as small as it is on a phone. You are not told what the defender is.
For A and for B: "is" = what it is and what it does in battle, guessed from the picture alone, at most 8 words.
Score 1-10: read (a child names it at a glance at the small size), silhouette (bold, distinct outline at the small
size), colour (clear colour groups with one accent, not one orange-brown mass), style (friendly hand-painted
fantasy, chunky clean forms, no thin fiddly parts).
Then say which is better overall and the 3 biggest flaws of the better one with a concrete fix each.
Answer ONLY with JSON: {"A":{"is":"...","read":n,"silhouette":n,"colour":n,"style":n},"B":{...},"better":"A"|"B","flaws":["..."]}"""


def card(src, letter, out):
    im = Image.open(src).convert("RGBA")
    bg = Image.new("RGBA", im.size, "white")
    bg.alpha_composite(im)
    im = bg.convert("RGB").resize((768, 768), Image.LANCZOS)
    sheet = Image.new("RGB", (768 + 150, 768), "white")
    sheet.paste(im, (0, 0))
    sheet.paste(im.resize((96, 96), Image.LANCZOS), (768 + 27, 80))
    d = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf", 44)
    except OSError:
        font = ImageFont.load_default()
    d.text((768 + 55, 14), letter, fill=(20, 20, 20), font=font)
    sheet.save(out)
    return out


def main(old_dir, ids, runs=3):
    for id in ids:
        d = pipeline.folder(id)
        work = os.path.join(d, "work")
        os.makedirs(work, exist_ok=True)
        old, new = os.path.join(old_dir, id, "hero.png"), os.path.join(d, "hero.png")
        rows, who, flaws, wins = {"old": [], "new": []}, set(), [], 0
        for i in range(runs):
            flip = random.random() < 0.5   # (flip: the new painting is A)
            a, b = (new, old) if flip else (old, new)
            m, text = pipeline.codex_text(PROMPT, [card(a, "A", os.path.join(work, "blind_A.png")),
                                                   card(b, "B", os.path.join(work, "blind_B.png"))], pipeline.JUDGE_MODEL)
            j = pipeline.parse_json(text)
            n, o = (j["A"], j["B"]) if flip else (j["B"], j["A"])
            rows["new"].append(n)
            rows["old"].append(o)
            who.add(m)
            if (j.get("better") == "A") == flip:
                wins += 1
                flaws += j.get("flaws", [])
        mean = {k: {s: round(statistics.mean(float(r[s]) for r in v), 1) for s in KEYS} for k, v in rows.items()}
        res = dict(id=id, judge=sorted(who), effort=pipeline.EFFORT, runs=runs, new_wins=wins, scores=mean,
                   new_total=round(sum(mean["new"].values()), 1), old_total=round(sum(mean["old"].values()), 1),
                   new_is=[r.get("is") for r in rows["new"]], old_is=[r.get("is") for r in rows["old"]],
                   flaws=flaws[:6], passed=wins * 2 > runs)
        json.dump(res, open(os.path.join(d, "hero_blind.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
        pipeline.log(id, f"blind painting check by {sorted(who)} ({pipeline.EFFORT}): new {res['new_total']} of 40, old "
                         f"{res['old_total']}, new wins {wins} of {runs}, reads as {res['new_is']}")
        print(id, "new", res["new_total"], "old", res["old_total"], "wins", wins, "of", runs, res["new_is"], sorted(who), flush=True)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])
