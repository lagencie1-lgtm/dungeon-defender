"""Old against new, blind, by Astra 6.3 (2026-12-25). Both versions were photographed by the same camera, in the same light and with
the same surface; the judge sees "A" (above) and "B" (below), never which one is new, and the order is turned from run to run.

  python judge.py pictures <old take> <new takes>    pair pictures in blind/pairs/, key.json
  python judge.py run <n> [regex]                   one run over all pairs (run 0 and 1: every piece once in each order)
  python judge.py again <regex> <n>                 pieces changed after judging: only the runs from n on count
  python judge.py table                             result.json: grades, wins, faults named"""
import json
import os
import random
import re
import sys
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "reviews", "astra-20261224"))
import blind as B  # noqa: E402

OUT = os.path.join(HERE, "blind")
GAL = os.path.join(ROOT, "reviews", "gallery")
KEY = os.path.join(OUT, "pairs.json")
FONT = ImageFont.truetype("arialbd.ttf", 60)
WORN = ("front", "side", "back", "feet", "hand", "handside")
ASK = B.RUBRIC + """

The {n} attached pictures each show the SAME thing in two versions, A (above) and B (below): {list}
{how}
Look at every inch of both versions for FAULTS: a part that sits skewed or beside its place, floats, is missing or doubled; holes, gaps,
dark or bright spots that do not belong there; smeared, blurry or stretched paint; a side or the back painted worse than the front;
on a hero: armour not on the head, the shoulders, the arms or the feet, a weapon not in the hand.
Then decide which version is the better asset for the game. Which one is newer is not known to you. A small change of colour alone
is not better or worse.
Answer ONLY with JSON: {{"pictures": [{{"number": 1, "faults_A": ["..."], "faults_B": ["..."], "A": n, "B": n, "better": "A"|"B"|"same",
"clearly": true|false, "why": "..."}}]}}   (A and B are the overall grades; at most 3 faults each, where and what exactly)"""
SIDES = "In each version the row shows it from the front, a side, the back and the other side; a smaller picture, if there is one, shows it at its real size beside the hero on a phone."
HERO = "In each version the same hero wears the set: from the front, the side and the back, then the feet, the weapon hand from the front and from the side (his yellow skin is not judged)."
ICON = "Each version is shown big and, right of it, at its real size on a phone."


def row_of(folder, name):
    B.GAL = folder
    im = B.open_(name + "-sides")
    return im and B.stack(B.trim_row(im), B.open_(name + "-phone") or B.open_(name.removeprefix("new_") + "-phone"))


def worn(folder, name):
    B.GAL = folder
    ims = [B.open_("%s-worn%s" % (name, w)) for w in WORN]
    ims = [im.crop((im.width // 2 - 300, 0, im.width // 2 + 300, im.height)).resize((466, int(im.height * 466 / 600)), Image.LANCZOS) for im in ims if im]
    if not ims:
        return None
    s = Image.new("RGB", (1400, ims[0].height * ((len(ims) + 2) // 3)))
    for i, im in enumerate(ims):
        s.paste(im, (i % 3 * 467, i // 3 * ims[0].height))
    return s


def icon(path):
    im = Image.open(path).convert("RGBA")
    s = Image.new("RGB", (1400, 420), (52, 58, 74))
    for x, w in ((400, 400), (900, 64)):
        a = im.resize((w, w), Image.LANCZOS)
        s.paste(a, (x, 210 - w // 2), a)
    return s


def pair(a, b, f):
    s = Image.new("RGB", (1480, a.height + b.height + 20))
    s.paste(a, (80, 0))
    s.paste(b, (80, a.height + 20))
    d = ImageDraw.Draw(s)
    d.text((15, 20), "A", fill="white", font=FONT)
    d.text((15, a.height + 40), "B", fill="white", font=FONT)
    s.save(f)


def pictures(old, new):
    os.makedirs(os.path.join(OUT, "pairs"), exist_ok=True)
    olds = [os.path.join(GAL, t) for t in old.split(",")]                       # (the newest take first as well)
    pick = lambda name: next((t for t in olds if os.path.exists(os.path.join(t, name + ".png"))), olds[-1])  # noqa: E731
    key = json.load(open(KEY)) if os.path.exists(KEY) else {}
    import cards
    todo, seen, PIECES = [], set(), set(cards.pieces())
    for new in [os.path.join(GAL, t) for t in new.split(",") if t != "-"]:      # (the newest take first)
        for f in sorted(os.listdir(new)):
            n = f[:-4]
            if not n.endswith(("-sides", "-wornfront")):
                continue
            real = n.endswith("-sides") and not n.startswith("new_")
            if real:                                     # (a take of the uploaded pieces: they stand there under their own names)
                if not os.path.exists(os.path.join(new, "uploaded.txt")) or n[:-6] not in PIECES:
                    continue
                n = "new_" + n
            if n in seen:
                continue
            seen.add(n)
            if n.startswith("new_") and n.endswith("-sides"):
                k = n[4:-6]
                todo.append((k, "model", row_of(pick(k + "-sides"), k), row_of(new, k if real else "new_" + k)))
            elif n.endswith("-wornfront"):
                k = n[:-10]
                todo.append(("worn " + k, "worn", worn(pick(k + "-wornfront"), k), worn(new, k)))
    icons = os.path.join(ROOT, "art", "cycles", "icons")
    for f in sorted(os.listdir(icons)):
        if f.endswith(".png"):
            src = [p for p in (os.path.join(ROOT, "art", "icons", d, f) for d in ("", "units")) if os.path.exists(p)]
            todo.append(("icon " + f[:-4], "icon", icon(src[0]) if src else None, icon(os.path.join(icons, f))))
    for k, kind, a, b in todo:
        if not a or not b:
            print("no pair", k, "old" if not a else "new")
            continue
        code = (key.get(k) or {}).get("code") or "%04x" % random.randrange(65536)
        key[k] = {**key.get(k, {}), "code": code, "kind": kind}
        pair(a, b, os.path.join(OUT, "pairs", code + "-0.jpg"))   # old above
        pair(b, a, os.path.join(OUT, "pairs", code + "-1.jpg"))   # new above
    json.dump(key, open(KEY, "w"), indent=1)
    print(len(key), "pairs")


def again(rx, first):
    """pieces that changed after they were judged: only the runs from this one on count"""
    key = json.load(open(KEY))
    for k in key:
        if re.search(rx, k):
            key[k]["from"] = int(first)
    json.dump(key, open(KEY, "w"), indent=1)


def turned(k, run):
    """is the new one above?  (half of the pieces each way in one run, the other way round in the next)"""
    return (int(json.load(open(KEY))[k]["code"], 16) + run) % 2


def what(k, kind):
    if kind == "worn":
        return "a hero in a full set of armour with a weapon"
    if kind == "icon":
        return "an icon"
    g = re.match(r"gear_(\w+?)(_|$)", k)
    return ("a piece of the hero's gear (%s)" % g.group(1)) if g else "a " + B.kind_of(k)


def run(n, rx=""):
    n, key = int(n), json.load(open(KEY))
    d = os.path.join(OUT, "run%d" % n)
    os.makedirs(d, exist_ok=True)
    asked = {k for f in os.listdir(d) if f.endswith(".list") and os.path.exists(os.path.join(d, f[:-5] + ".json")) for k, _ in json.load(open(os.path.join(d, f)))}
    rnd = random.Random(n + 7)
    jobs = []
    for kind, how in (("model", SIDES), ("worn", HERO), ("icon", ICON)):
        ks = [k for k in key if key[k]["kind"] == kind and re.search(rx, k) and k not in asked]
        rnd.shuffle(ks)
        size = 2 if kind == "worn" else 4
        for i in range(0, len(ks), size):
            g = ks[i:i + size]
            t = os.path.join(d, "%s-%04x" % (kind, rnd.randrange(65536)))
            json.dump([[k, turned(k, n)] for k in g], open(t + ".list", "w"))        # (which way round is written down with the question)
            files = [os.path.join(OUT, "pairs", "%s-%d.jpg" % (key[k]["code"], turned(k, n))) for k in g]
            jobs.append((t + ".json", ASK.format(n=len(g), how=how, list="; ".join("%d: %s" % (j + 1, what(k, kind)) for j, k in enumerate(g))), files))
    print(len(jobs), "questions", flush=True)
    stop = []

    def one(j):
        for _ in range(2):
            if stop:
                return
            try:
                return B.ask(*j)
            except (Exception, SystemExit) as e:  # noqa: BLE001
                if "LIMIT" in str(e):
                    stop.append(1)
                print("failed", os.path.basename(j[0]), str(e)[:200], flush=True)
    with ThreadPoolExecutor(4) as ex:
        list(ex.map(one, jobs))
    print("run", n, "answered", sum(os.path.exists(j[0]) for j in jobs), "of", len(jobs), "LIMIT" if stop else "")


def table():
    key, res = json.load(open(KEY)), {}
    for d in sorted(x for x in os.listdir(OUT) if x.startswith("run")):
        n = int(d[3:])
        for f in sorted(os.listdir(os.path.join(OUT, d))):
            if not f.endswith(".json"):
                continue
            ks = json.load(open(os.path.join(OUT, d, f[:-5] + ".list")))
            for p in json.load(open(os.path.join(OUT, d, f)))["data"]["pictures"]:
                k, above = ks[p["number"] - 1]
                if k not in key or n < key[k].get("from", 0):
                    continue
                new = "A" if above else "B"
                old = "B" if new == "A" else "A"
                r = res.setdefault(k, {"old": [], "new": [], "won": 0, "lost": 0, "clearly": 0, "faults_old": [], "faults_new": [], "why": []})
                r["old"].append(p[old])
                r["new"].append(p[new])
                r["won"] += p["better"] == new
                r["lost"] += p["better"] == old
                r["clearly"] += (p["better"] == new) - (p["better"] == old) if p["clearly"] else 0
                r["faults_old"] += p["faults_" + old]
                r["faults_new"] += p["faults_" + new]
                r["why"].append(("new: " if p["better"] == new else "old: " if p["better"] == old else "same: ") + p["why"].replace("Version ", "").strip())
    json.dump(res, open(os.path.join(HERE, "result.json"), "w"), indent=1)
    m = lambda l: sum(l) / max(1, len(l))  # noqa: E731
    for k, r in sorted(res.items(), key=lambda x: (x[1]["won"] - x[1]["lost"], m(x[1]["new"]) - m(x[1]["old"]))):
        print("%-46s old %.1f new %.1f won %d lost %d clearly %+d" % (k, m(r["old"]), m(r["new"]), r["won"], r["lost"], r["clearly"]))
    print(len(res), "pieces of", len(key), "| new better", sum(r["won"] > r["lost"] for r in res.values()), "old better", sum(r["won"] < r["lost"] for r in res.values()),
          "| mean old %.2f new %.2f" % (m([m(r["old"]) for r in res.values()]), m([m(r["new"]) for r in res.values()])))


if __name__ == "__main__":
    {"pictures": pictures, "run": run, "again": again, "table": table}[sys.argv[1]](*sys.argv[2:])
