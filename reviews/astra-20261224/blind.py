"""Blind art check of the live game (v105), 2026-12-24 (Lemp: "Start a new blind check with codex astra 6-3 for the
graphical assets and in the end it should check if it can increase the assets quality without using new tripo models").
Pictures: scripts/asset_gallery.py v105 (live models, paints and icons, loaded by the game, in a run's light).

  python blind.py collect        pictures -> blind/img/<code>.png + manifest.json
  python blind.py judge <run>    Astra 6.3 scores every picture, 6 mixed ones a call; each run has its own shuffle
  python blind.py table          scores.json: mean of the runs, spread, flaws

The judge sees a random code and the kind of thing (defender, monster ...), never its name, its level, how it was made
or an earlier score, and in the scoring round it is not asked for fixes."""
import json
import os
import random
import re
import statistics
import string
import sys
import time
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "art", "tripo"))
from pipeline import codex_text  # noqa: E402

GAL = os.path.join(ROOT, "reviews", "gallery", "v105b")   # (the first take, v105, caught many paints before they had streamed in sharp: blind_soft, scores_soft.json)
IMG = os.path.join(HERE, "blind", "img")
MAN = os.path.join(HERE, "blind", "manifest.json")
MODEL = "gpt-6.3-astra"
SETS = ["brambleguard", "cinderforge", "hearthwatch", "lanternwood", "moonstone", "riftkeeper", "rimewarden", "suncrest"]
KEYS = ("shape", "paint", "colour", "read", "overall")


def kind_of(name):
    if name.startswith(("mastery_", "unit_banner")):
        return "small banner that stands beside a defender"
    if name.startswith("tower_barricade"):
        return "wall that blocks the monsters' road"
    if name.startswith("tower_"):
        return "defender (tower) the player builds"
    if name.startswith("pet_"):
        return "pet that follows the hero"
    if name.startswith(("enemy_", "boss_", "raid_")) or name in ("thunder_roc", "cliff_ogre", "crypt_skeleton"):
        return "monster (in its rest pose)"
    if name in ("ranger_archer", "guard_post_guard", "keep_smith"):
        return "small helper figure"
    if name.startswith("hub_training"):
        return "training dummy"
    return "building or prop of the game world"


def group_of(name):
    if name.startswith("tower_"):
        tail = name.split("_")[-1]
        if tail in ("frostfall", "scrapworks"):
            return "Skins"
        if re.fullmatch(r"l\d|root|thorn", tail):
            return "Defenders"
        return "Summoned units"
    if name.startswith(("mastery_", "unit_banner")):
        return "Banners"
    if name.startswith("pet_"):
        return "Pets"
    if kind_of(name).startswith("monster"):
        return "Monsters and bosses"
    if name.startswith("plaza_"):
        return "Trading Plaza"
    if name.startswith(("mapkit_", "map_", "tree_", "crystal_")):
        return "Map pieces"
    if name.startswith(("keep_", "hub_")):
        return "Outpost"
    return "Figures"


def open_(key):
    p = os.path.join(GAL, key + ".png")
    return Image.open(p).convert("RGB") if os.path.exists(p) else None


def trim_row(im):
    """the row of four sides, cut to the models: what differs from the plain floor"""
    import numpy as np
    from PIL import ImageFilter
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(3))).astype(int)[45:]
    row = np.median(a, axis=1, keepdims=True)
    d = np.abs(a - row).sum(axis=2) > 70
    ys, xs = np.where(d)
    if len(xs) < 50:
        return im
    x0, x1 = np.percentile(xs, [0.05, 99.95])
    y0, y1 = np.percentile(ys, [0.05, 99.95])
    m = 24
    return im.crop((max(0, int(x0) - m), max(0, int(y0) + 45 - m), min(im.width, int(x1) + m), min(im.height, int(y1) + 45 + m)))


def fit(im, w, h):
    f = min(w / im.width, h / im.height)
    return im.resize((max(1, int(im.width * f)), max(1, int(im.height * f))), Image.LANCZOS)


def stack(top, below):
    W = 1400
    top = fit(top, W, 620)
    H = top.height + (10 + below.height if below else 0)
    s = Image.new("RGB", (W, H), (30, 30, 30))
    s.paste(top, ((W - top.width) // 2, 0))
    if below:
        s.paste(below, ((W - below.width) // 2, top.height + 10))
    return s


def pieces():
    """gear pieces, several to a sheet with numbers"""
    names = sorted(k[:-6] for k in json.load(open(os.path.join(GAL, "views.json"))) if k.startswith("gear_") and k.endswith("-sides"))
    out = {}
    for s in SETS + [""]:
        mine = [n for n in names if (n.endswith("_" + s) if s else not n.endswith(tuple("_" + x for x in SETS)))]
        arms = [n for n in mine if re.search(r"sword|bow|staff|wrench|quiver|pack", n)]
        for label, group in (("weapons", arms), ("armour", [n for n in mine if n not in arms])):
            for i in range(0, len(group), 8):
                out["%s %s%s" % (s or "basic", label, " %d" % (i // 8 + 1) if len(group) > 8 else "")] = group[i:i + 8]
    return out


def collect():
    os.makedirs(IMG, exist_ok=True)
    font = ImageFont.truetype("arialbd.ttf", 30)
    man = {}

    def add(im, **info):
        while True:
            c = "".join(random.choice(string.ascii_uppercase + string.digits) for _ in range(5))
            if c not in man:
                break
        im.save(os.path.join(IMG, c + ".png"))
        man[c] = info
    views = json.load(open(os.path.join(GAL, "views.json")))
    for key, v in views.items():
        name = v["asset"]
        if v["kind"] == "sides" and not name.startswith("gear_"):
            phone = open_(name + "-phone")
            add(stack(trim_row(open_(key)), phone), type="model", names=[name], kind=kind_of(name), group=group_of(name),
                phone=phone is not None)
        elif v["kind"] == "wornfront":
            row = [open_("%s-worn%s" % (name, x)) for x in ("front", "side", "back", "feet")]
            row = [im.crop((im.width // 2 - 300, 0, im.width // 2 + 300, im.height)).resize((350, int(im.height * 350 / 600)), Image.LANCZOS) for im in row if im]
            top = Image.new("RGB", (1400, row[0].height))
            for i, im in enumerate(row):
                top.paste(im, (i * 350, 0))
            add(stack(top, open_(name + "-wornphone")), type="model", names=["worn " + name], kind="hero wearing a full set of armour with its sword",
                group="Armour sets, worn", phone=True)
        elif v["kind"] == "icons":
            add(open_(key), type="sheet", names=name.split(","), kind="icons and screen parts", group="Icons")
    for label, names in pieces().items():
        sheet = Image.new("RGB", (1400, 260 * ((len(names) + 1) // 2)), (30, 30, 30))
        d = ImageDraw.Draw(sheet)
        for i, n in enumerate(names):
            im = fit(trim_row(open_(n + "-sides")), 640, 250)
            x, y = (i % 2) * 700, (i // 2) * 260
            sheet.paste(im, (x + 50 + (640 - im.width) // 2, y + 5))
            d.text((x + 10, y + 5), str(i + 1), fill="white", font=font)
        add(sheet, type="sheet", names=names, kind="weapons" if "weapons" in label else "armour pieces", group="Gear pieces")
    json.dump(man, open(MAN, "w"), indent=1)
    print(len(man), "pictures,", sum(len(v["names"]) for v in man.values()), "assets")


RUBRIC = """You are a harsh, independent art director for hand-painted stylised fantasy games. The game: a Roblox tower defence for 9-13
year olds, played on phones first. Its bar is "as good as the best painted mobile tower defence games".
Score 1 to 10 and use the whole scale: 10 = nothing left to improve, could be on the store page of the best game of its
kind; 8 = good, small flaws; 6 = usable, clear flaws; 4 = weak, a child would call it ugly or not know what it is; 2 = broken.
- "shape": a clear, appealing silhouette and clean forms from every side; no melted, lumpy, doubled or missing parts
- "paint": sharp, deliberate hand-painted texture on every side; no smears, stretched or blurry patches, seams, dirty spots
- "colour": parts separate by colour and light and dark; not washed out, not muddy, not all one colour, not garish
- "read": at small phone size a child sees at once what it is
- "overall": your own grade of the asset as a whole, not an average
Then name its up to 3 most important visible flaws: where and what exactly. Say only what you can see; no fixes; if there is
nothing wrong, give an empty list."""
MODELS_ASK = RUBRIC + """

The {n} attached pictures each show ONE 3D model of the game, on a plain test floor. Top row: the same model from the front, a
side, the back and the other side. Where there is a second, smaller picture below, it shows the model at its real size beside the
player's hero from the game's own camera on a phone (the hero, his yellow skin, the floor, the sky and the haze are not judged).
Judge each picture on its own; they do not belong together.
{list}
Answer ONLY with JSON: {{"pictures": [{{"code": "...", "seen": "<what it is, up to 6 words>", "shape": n, "paint": n, "colour": n,
"read": n, "overall": n, "flaws": ["..."]}}]}}"""
SHEET_ASK = RUBRIC + """

The attached picture is a sheet of {n} separate {kind} of the game, numbered 1 to {n}. {how}
Judge each number on its own.
Answer ONLY with JSON: {{"items": [{{"number": 1, "seen": "<what it is, up to 6 words>", "shape": n, "paint": n, "colour": n,
"read": n, "overall": n, "flaws": ["..."]}}]}}"""


def ask(target, prompt, images):
    if os.path.exists(target):
        return
    t = time.time()
    model, text = codex_text(prompt, images, MODEL)
    assert model == MODEL, "answered by " + model
    data = json.loads(re.search(r"\{.*\}", text, re.S).group(0))
    json.dump({"model": model, "data": data}, open(target, "w"), indent=1)
    print(time.strftime("%H:%M:%S"), os.path.basename(target), model, "%.0fs" % (time.time() - t), flush=True)


def judge(run):
    man = json.load(open(MAN))
    d = os.path.join(HERE, "blind", "run" + run)
    os.makedirs(d, exist_ok=True)
    order = os.path.join(d, "order.json")
    if not os.path.exists(order):
        codes = [c for c, v in man.items() if v["type"] == "model"]
        random.shuffle(codes)
        json.dump([codes[i:i + 6] for i in range(0, len(codes), 6)], open(order, "w"))
    jobs = []
    for i, cs in enumerate(json.load(open(order))):
        listing = "\n".join("Picture %d: code %s, a %s" % (k + 1, c, man[c]["kind"]) for k, c in enumerate(cs))
        jobs.append((os.path.join(d, "models-%03d.json" % i), MODELS_ASK.format(n=len(cs), list=listing), [os.path.join(IMG, c + ".png") for c in cs]))
    for c, v in man.items():
        if v["type"] == "sheet":
            how = ("Each is shown big and, right of it, at its real size on a phone." if v["group"] == "Icons"
                   else "Each is one 3D model shown from the front, a side, the back and the other side; the hero wears or holds it.")
            jobs.append((os.path.join(d, "sheet-%s.json" % c), SHEET_ASK.format(n=len(v["names"]), kind=v["kind"], how=how), [os.path.join(IMG, c + ".png")]))
    random.shuffle(jobs)
    stop = []

    def one(j):
        if stop:
            return
        for again in range(2):
            try:
                return ask(*j)
            except SystemExit as e:
                if "LIMIT" in str(e):
                    stop.append(1)
                    print("CODEX LIMIT", flush=True)
                    return
                print("failed", os.path.basename(j[0]), str(e)[:200], flush=True)
            except Exception as e:  # noqa: BLE001
                print("failed", os.path.basename(j[0]), str(e)[:200], flush=True)
    with ThreadPoolExecutor(4) as ex:
        list(ex.map(one, jobs))
    print("run", run, "done", sum(os.path.exists(j[0]) for j in jobs), "of", len(jobs))


def table():
    man = json.load(open(MAN))
    rows = {}
    for run in sorted(x for x in os.listdir(os.path.join(HERE, "blind")) if x.startswith("run")):
        d = os.path.join(HERE, "blind", run)
        for f in sorted(os.listdir(d)):
            if f == "order.json":
                continue
            # (a shoulder pad is wrapped round the arm: alone it is no picture of what a player sees; judged worn)
            data = json.load(open(os.path.join(d, f)))["data"]
            if f.startswith("models"):
                items = [(man[p["code"]]["names"][0], man[p["code"]]["group"], p) for p in data["pictures"] if p.get("code") in man]
            else:
                v = man[f[6:-5]]
                items = [(v["names"][int(p["number"]) - 1], v["group"], p) for p in data["items"] if int(p["number"]) <= len(v["names"])]
            for name, group, p in items:
                name = "icon " + name if group == "Icons" else name   # (a pet's icon has the pet's own name)
                rows.setdefault(name, {"group": group, "runs": []})["runs"].append(p)
    rows = {n: v for n, v in rows.items() if not n.startswith("gear_padl")}
    for v in rows.values():
        v["mean"] = {k: round(statistics.mean(float(r[k]) for r in v["runs"]), 2) for k in KEYS}
        v["spread"] = max(float(r["overall"]) for r in v["runs"]) - min(float(r["overall"]) for r in v["runs"])
    json.dump(rows, open(os.path.join(HERE, "scores.json"), "w"), indent=1)
    groups = {}
    for n, v in rows.items():
        groups.setdefault(v["group"], []).append((v["mean"]["overall"], n))
    print(len(rows), "assets, mean difference between two runs %.2f" % statistics.mean(v["spread"] for v in rows.values()))
    for g, l in sorted(groups.items(), key=lambda x: statistics.mean(a for a, _ in x[1])):
        l.sort()
        print("%-22s %3d  mean %.2f  | " % (g, len(l), statistics.mean(a for a, _ in l)) + ", ".join("%s %.1f" % (n, a) for a, n in l[:7]))


if __name__ == "__main__":
    {"collect": collect, "table": table}.get(sys.argv[1], lambda: judge(sys.argv[2]))()
