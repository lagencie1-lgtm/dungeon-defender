"""Did the trials help? Two blind tests by Astra 6.3 of the same camera's pictures (gallery takes v105b and trial1):
  single   every trial and its live piece as single pictures, mixed with 12 other live models, the scoring round's own words
  pair     live and trial side by side as "A" and "B", four times each, the order turned half the time
  python ab.py -> ab.json, trial pictures in blind/ab/"""
import json
import os
import random
import sys
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageDraw, ImageFont

import blind as B

TAKE = os.path.join(B.ROOT, "reviews", "gallery", sys.argv[1] if len(sys.argv) > 1 else "trial1")
OUT = os.path.join(B.HERE, "blind", "ab")
PAIR = B.RUBRIC + """

The {n} attached pictures each show the SAME kind of thing in two versions, A (above) and B (below): {list}
In each version the top row shows it from the front, a side, the back and the other side; a smaller picture, if there is one,
shows it at its real size beside the player's hero on a phone. Judge what you see; which version is newer is not known to you.
Answer ONLY with JSON: {{"pictures": [{{"number": 1, "A": n, "B": n, "better": "A"|"B"|"same", "clearly": true|false, "why": "..."}}]}}
(A and B are the overall grades)"""


def picture(folder, name):
    B.GAL = folder
    return B.stack(B.trim_row(B.open_(name + "-sides")), B.open_(name + "-phone"))


def main():
    os.makedirs(OUT, exist_ok=True)
    rnd = random.Random(24)
    trials = json.load(open(os.path.join(B.ROOT, "tools", "trials", "trials.json")))
    live = os.path.join(B.ROOT, "reviews", "gallery", "v105b")
    pics = {}
    for t in trials:
        pics[t["name"]] = picture(TAKE, t["name"])
        pics[t["like"]] = picture(live, t["like"])
    man = json.load(open(B.MAN))
    other = [v["names"][0] for v in man.values() if v["type"] == "model" and not v["names"][0].startswith("worn") and v["names"][0] not in pics]
    for n in rnd.sample(other, 24 - len(pics) if len(pics) < 24 else 0):
        pics[n] = picture(live, n)
    codes = {}
    for n, im in pics.items():
        c = "".join(rnd.choice("ABCDEFGHJKLMNPQRSTUVWXYZ23456789") for _ in range(5))
        codes[c] = n
        im.save(os.path.join(OUT, c + ".png"))
    like = {t["name"]: t["like"] for t in trials}
    jobs = []
    for run in range(3):
        order = list(codes)
        rnd.shuffle(order)
        for i in range(0, len(order), 6):
            cs = order[i:i + 6]
            listing = "\n".join("Picture %d: code %s, a %s" % (k + 1, c, "weapon" if "gear_" in codes[c] else B.kind_of(like.get(codes[c], codes[c]))) for k, c in enumerate(cs))
            jobs.append((os.path.join(OUT, "single-%d-%d.json" % (run, i // 6)), B.MODELS_ASK.format(n=len(cs), list=listing), [os.path.join(OUT, c + ".png") for c in cs]))
    font = ImageFont.truetype("arialbd.ttf", 60)
    key = {}
    for run in range(4):
        order = list(trials)
        rnd.shuffle(order)
        files, names = [], []
        for k, t in enumerate(order):
            first = (run + trials.index(t)) % 2 == 0   # trial is A half the time
            a, b = (t["name"], t["like"]) if first else (t["like"], t["name"])
            ia, ib = pics[a], pics[b]
            s = Image.new("RGB", (1480, ia.height + ib.height + 20), (0, 0, 0))
            s.paste(ia, (80, 0)); s.paste(ib, (80, ia.height + 20))
            d = ImageDraw.Draw(s)
            d.text((15, 20), "A", fill="white", font=font); d.text((15, ia.height + 40), "B", fill="white", font=font)
            f = os.path.join(OUT, "pair-%d-%d.png" % (run, k))
            s.save(f); files.append(f); names.append(t["like"])
            key["%d-%d" % (run, k + 1)] = [t["like"], "A" if first else "B"]
        kinds = ", ".join("%d: %s" % (i + 1, "a bow" if "bow" in n else "a prop or map piece") for i, n in enumerate(names))
        jobs.append((os.path.join(OUT, "pairs-%d.json" % run), PAIR.format(n=len(files), list=kinds), files))
    json.dump({"codes": codes, "pairs": key}, open(os.path.join(OUT, "key.json"), "w"), indent=1)

    def one(j):
        try:
            B.ask(*j)
        except (Exception, SystemExit) as e:  # noqa: BLE001
            print("failed", os.path.basename(j[0]), str(e)[:200], flush=True)
    with ThreadPoolExecutor(4) as ex:
        list(ex.map(one, jobs))
    res = {t["like"]: {"live": [], "trial": [], "pair_live": [], "pair_trial": [], "won": 0, "clearly": 0, "asked": 0, "why": [], "flaws": []} for t in trials}
    back = {t["name"]: t["like"] for t in trials}
    for f in sorted(os.listdir(OUT)):
        if f.startswith("single-"):
            for p in json.load(open(os.path.join(OUT, f)))["data"]["pictures"]:
                n = codes.get(p["code"])
                if n in back:
                    res[back[n]]["trial"].append(p["overall"]); res[back[n]]["flaws"] += p["flaws"]
                elif n in res:
                    res[n]["live"].append(p["overall"])
        elif f.startswith("pairs-") :
            for p in json.load(open(os.path.join(OUT, f)))["data"]["pictures"]:
                n, side = key["%s-%d" % (f[6:-5], p["number"])]
                r = res[n]
                r["asked"] += 1; r["won"] += p["better"] == side; r["clearly"] += p["better"] == side and bool(p["clearly"])
                r["pair_trial"].append(p[side]); r["pair_live"].append(p["B" if side == "A" else "A"]); r["why"].append(p["why"])
    json.dump(res, open(os.path.join(B.HERE, "ab.json"), "w"), indent=1)
    m = lambda l: sum(l) / max(1, len(l))
    for n, r in res.items():
        print("%-24s single live %.1f trial %.1f %s | pair live %.1f trial %.1f, trial better %d of %d (clearly %d)" % (
            n, m(r["live"]), m(r["trial"]), r["trial"], m(r["pair_live"]), m(r["pair_trial"]), r["won"], r["asked"], r["clearly"]))
        print("    flaws:", " | ".join(r["flaws"][:6]))


main()
