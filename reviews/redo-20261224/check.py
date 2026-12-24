"""The new blind check of the 114 weak pieces (Lemp 2026-12-24: "make work for all ... then make new blind check ... give me a
list of all before after"). Same camera, same words, same judge (Astra 6.3) as reviews/astra-20261224.
  python check.py pictures <takes>        live (v105b) and new pictures of every piece -> pics/ (takes, comma list: later ones win)
  python check.py judge [only,keys]       singles: old and new mixed with good live pieces, two rounds; pairs: two rounds, order turned
  python check.py table                   result.json and a table
The judge never sees a name, which one is new, or how it was made."""
import json
import os
import random
import re
import statistics
import sys
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "reviews", "astra-20261224"))
import blind as B  # noqa: E402

GAL = os.path.join(ROOT, "reviews", "gallery")
LIVE = os.path.join(GAL, "v105b")
PICS, OUT = os.path.join(HERE, "pics"), os.path.join(HERE, "blind")
KEYS = list(json.load(open(os.path.join(ROOT, "reviews", "astra-20261224", "fixes.json"), encoding="utf-8")))
SCORES = json.load(open(os.path.join(ROOT, "reviews", "astra-20261224", "scores.json"), encoding="utf-8"))
ICONS = {"item_mail": "art/icons/item_mail.png", "scrap": "art/icons/scrap.png", "chest_raid": "art/raid_pictures/chest_raid.png", "raid_shield": "art/raid_pictures/raid_shield.png",
         "raid_banner_rocseyrie": "art/raid_pictures/raid_banner_rocseyrie.png", "unit_titanballista": "art/icons/units/unit_titanballista.png",
         "unit_dragonmawcannon": "art/icons/units/unit_dragonmawcannon.png", "unit_ancientrootwall": "art/icons/units/unit_ancientrootwall.png"}
PAIR = B.RUBRIC + """

The {n} attached pictures each show the SAME kind of thing in two versions, A (above) and B (below): {list}
A 3D model is shown from the front, a side, the back and the other side; a smaller picture, if there is one, shows it at its real
size beside the player's hero on a phone. Judge what you see; which version is newer is not known to you.
Answer ONLY with JSON: {{"pictures": [{{"number": 1, "A": n, "B": n, "better": "A"|"B"|"same", "clearly": true|false, "why": "..."}}]}}
(A and B are the overall grades)"""


def fname(k):
    return re.sub(r"\W+", "_", k)


def kind(k):
    if k.startswith("icon "):
        return "flat 2D icon or picture (big, and at its real size on a phone)"
    if k.startswith("worn "):
        return "hero wearing a full set of armour with its sword"
    if re.match(r"gear_(sword|bow|staff|wrench)", k):
        return "weapon"
    if k == "raid_seal":        # (it was called a monster in the first check; it is the stone the raid party has to break)
        return "sealed magic standing stone, a target the players must break"
    return "armour piece" if k.startswith("gear_") else B.kind_of(k)


def model(folder, name, gear):
    B.GAL = folder
    s = B.open_(name + "-sides")
    return s and B.stack(B.trim_row(s), None if gear else B.open_(name + "-phone"))


def worn(folder, name):
    B.GAL = folder
    row = [B.open_("%s-worn%s" % (name, x)) for x in ("front", "side", "back", "feet")]
    if not all(row):
        return None
    top = Image.new("RGB", (1400, 432))
    for i, im in enumerate(row):
        top.paste(im.crop((im.width // 2 - 300, 0, im.width // 2 + 300, im.height)).resize((350, int(im.height * 350 / 600)), Image.LANCZOS), (i * 350, 0))
    return B.stack(top, B.open_(name + "-wornphone"))


def icon(path):
    im = Image.open(path).convert("RGBA")
    s = Image.new("RGB", (900, 520), (52, 58, 74))
    big, small = im.resize((480, 480), Image.LANCZOS), im.resize((56, 56), Image.LANCZOS)
    s.paste(big, (20, 20), big)
    s.paste(small, (660, 230), small)
    return s


def pictures(takes):
    os.makedirs(PICS, exist_ok=True)
    folders = [os.path.join(GAL, t) for t in takes.split(",")]
    missing = []
    for k in KEYS:
        new = None
        if k.startswith("icon "):
            n = k[5:]
            live = os.path.join(ROOT, ICONS[n])
            old, new = icon(live), icon(os.path.join(ROOT, "tools", "redo", "icons", n + ".png"))
        elif k.startswith("worn "):
            old = worn(LIVE, k[5:])
            for f in folders:
                new = worn(f, k[5:]) or new
        else:
            gear = k.startswith("gear_")
            old = model(LIVE, k, gear)
            for f in folders:
                new = model(f, "trial_" + k, gear) or (k == "keep_well" and model(f, "trial_well", gear)) or new
        if old:
            old.save(os.path.join(PICS, fname(k) + "_old.png"))
        if new:
            new.save(os.path.join(PICS, fname(k) + "_new.png"))
        if not (old and new):
            missing.append(k)
    good = [k for k, v in SCORES.items() if v["mean"]["overall"] >= 7.5 and not k.startswith(("icon", "worn", "gear"))]
    random.Random(5).shuffle(good)
    for k in good[:36]:
        model(LIVE, k, False).save(os.path.join(PICS, "GOOD_" + fname(k) + ".png"))
    print("missing:", missing)


def judge(only, tag="a"):
    d = os.path.join(OUT, tag)
    os.makedirs(d, exist_ok=True)
    rnd = random.Random(tag + "x")
    keys = [k for k in KEYS if (not only or k in only) and os.path.exists(os.path.join(PICS, fname(k) + "_new.png"))]
    items = [(k, v, os.path.join(PICS, "%s_%s.png" % (fname(k), v))) for k in keys for v in ("old", "new")]
    good = [(f[5:-4], "good", os.path.join(PICS, f)) for f in sorted(os.listdir(PICS)) if f.startswith("GOOD_")]
    items += good[:max(6, len(keys) // 3)]
    codes, jobs = {}, []
    for k, v, p in items:
        c = "".join(rnd.choice("ABCDEFGHJKLMNPQRSTUVWXYZ23456789") for _ in range(5))
        codes[c] = [k, v]
        Image.open(p).save(os.path.join(d, c + ".png"))
    for run in range(2):
        order = list(codes)
        rnd.shuffle(order)
        for i in range(0, len(order), 6):
            cs = order[i:i + 6]
            text = "\n".join("Picture %d: code %s, a %s" % (n + 1, c, kind(codes[c][0]) if codes[c][1] != "good" else B.kind_of(codes[c][0])) for n, c in enumerate(cs))
            jobs.append((os.path.join(d, "single-%d-%d.json" % (run, i // 6)), B.MODELS_ASK.format(n=len(cs), list=text), [os.path.join(d, c + ".png") for c in cs]))
    font, sides = ImageFont.truetype("arialbd.ttf", 60), {}
    for run in range(2):
        order = list(keys)
        rnd.shuffle(order)
        for i in range(0, len(order), 5):
            files = []
            for n, k in enumerate(order[i:i + 5]):
                first = (run + keys.index(k)) % 2 == 0
                im = [Image.open(os.path.join(PICS, "%s_%s.png" % (fname(k), v))) for v in (("new", "old") if first else ("old", "new"))]
                s = Image.new("RGB", (max(im[0].width, im[1].width) + 80, im[0].height + im[1].height + 20))
                s.paste(im[0], (80, 0))
                s.paste(im[1], (80, im[0].height + 20))
                dr = ImageDraw.Draw(s)
                dr.text((15, 20), "A", fill="white", font=font)
                dr.text((15, im[0].height + 40), "B", fill="white", font=font)
                f = os.path.join(d, "pair-%d-%d-%d.png" % (run, i // 5, n))
                s.save(f)
                files.append(f)
                sides["%d-%d-%d" % (run, i // 5, n + 1)] = [k, "A" if first else "B"]
            text = ", ".join("%d: a %s" % (n + 1, kind(k)) for n, k in enumerate(order[i:i + 5]))
            jobs.append((os.path.join(d, "pairs-%d-%d.json" % (run, i // 5)), PAIR.format(n=len(files), list=text), files))
    json.dump({"codes": codes, "sides": sides}, open(os.path.join(d, "key.json"), "w"), indent=1)
    rnd.shuffle(jobs)

    def one(j):
        for _ in range(3):
            try:
                return B.ask(*j)
            except (Exception, SystemExit) as e:  # noqa: BLE001
                print("failed", os.path.basename(j[0]), str(e)[:200], flush=True)
                if "LIMIT" in str(e):
                    return
    with ThreadPoolExecutor(6) as ex:
        list(ex.map(one, jobs))
    print("judged", sum(os.path.exists(j[0]) for j in jobs), "of", len(jobs), flush=True)


def table():
    """later tags win for the pieces they judged"""
    res = {}
    for tag in sorted(os.listdir(OUT)):
        d, mine = os.path.join(OUT, tag), {}
        key = json.load(open(os.path.join(d, "key.json")))
        for f in sorted(os.listdir(d)):
            if not re.match(r"(single|pairs)-.*json", f):
                continue
            for p in json.load(open(os.path.join(d, f)))["data"]["pictures"]:
                if f.startswith("single"):
                    k, v = key["codes"].get(p["code"], (None, None))
                    if v in ("old", "new"):
                        r = mine.setdefault(k, {"old": [], "new": [], "flaws": [], "why": [], "won": 0, "lost": 0, "asked": 0})
                        r[v].append(p["overall"])
                        if v == "new":
                            r["flaws"] += p["flaws"]
                else:
                    k, side = key["sides"]["%s-%d" % (f[6:-5], p["number"])]
                    r = mine.setdefault(k, {"old": [], "new": [], "flaws": [], "why": [], "won": 0, "lost": 0, "asked": 0})
                    r["asked"] += 1
                    r["won"] += p["better"] == side
                    r["lost"] += p["better"] not in (side, "same")
                    r["why"].append(p["why"])
        for k, r in mine.items():
            r["tag"] = tag
            res[k] = r
    for k, r in res.items():
        r["group"] = SCORES[k]["group"]
        r["first"] = SCORES[k]["mean"]["overall"]
        r["old_mean"], r["new_mean"] = (round(statistics.mean(r[v]), 2) if r[v] else None for v in ("old", "new"))
    json.dump(res, open(os.path.join(HERE, "result.json"), "w"), indent=1)
    for k, r in sorted(res.items(), key=lambda x: x[1]["new_mean"] or 0):
        print("%-42s old %.1f (first check %.1f)  new %.1f  pairs won %d lost %d of %d | %s" % (k, r["old_mean"] or 0, r["first"], r["new_mean"] or 0, r["won"], r["lost"], r["asked"], "; ".join(r["flaws"][:3])[:230]))
    a = [r for r in res.values() if r["old"] and r["new"]]
    print(len(a), "pieces: old %.2f new %.2f, 7+ %d, 8+ %d, not better %d" % (statistics.mean(r["old_mean"] for r in a), statistics.mean(r["new_mean"] for r in a),
          sum(r["new_mean"] >= 7 for r in a), sum(r["new_mean"] >= 8 for r in a), sum(r["new_mean"] <= r["old_mean"] for r in a)))


if __name__ == "__main__":
    if sys.argv[1] == "pictures":
        pictures(sys.argv[2])
    elif sys.argv[1] == "judge":
        judge(set(sys.argv[2].split(",")) if len(sys.argv) > 2 and sys.argv[2] else None, sys.argv[3] if len(sys.argv) > 3 else "a")
    else:
        table()
