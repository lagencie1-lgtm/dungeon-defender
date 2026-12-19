"""How beautiful are the battle maps? (Lemp 2026-12-08: "we need the maps to be visually beautiful")

  python scripts/map_beauty.py judge <take> [--runs 2] [--only CursedForest]
      Blind Codex judge (pipeline.JUDGE_MODEL: gpt-6.3-astra, medium) on five phone stills of a map tour take
      (reviews/maps/img/<take>-<Map>-<view>.jpg): spawn view, first lane view, overview, mid-fight view, portal
      approach. Scores 1-10 per aspect; the weakest aspect is the grade. Writes reviews/maps/beauty/<take>.json,
      a sheet per map and appends scores.md.
  python scripts/map_beauty.py paint <take> [--only CursedForest] [--views hero,overview]
      Codex paints the target picture over a still: same layout and camera, our painterly style, a rich environment,
      the lane still readable. Writes reviews/maps/beauty/target-<Map>-<view>.png.

The judge is told nothing about the maps' history or what is being changed (6A principle 19)."""
import json
import os
import re
import statistics
import sys
import time

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IMG = os.path.join(ROOT, "reviews", "maps", "img")
OUT = os.path.join(ROOT, "reviews", "maps", "beauty")
MAPS = ["CursedForest", "MagmaFortress", "CrystalCaves"]
NAMES = {"CursedForest": "Cursed Forest", "MagmaFortress": "Magma Fortress", "CrystalCaves": "Crystal Caves"}
# the map tour's views: hero = the run camera at the hero's start, lane1 = by the enemy gate, lane4 = the middle of
# the lane with a frozen wave and defenders, lane7 = the last stretch before the portal
VIEWS = [("hero", "spawn view"), ("lane1", "first lane view"), ("overview", "overview"),
         ("lane4", "mid-fight view"), ("lane7", "portal approach")]
ASPECTS = ["ground", "landmarks", "edges", "foliage_props", "light", "colour", "readability", "overall"]

sys.path.insert(0, os.path.join(ROOT, "art", "tripo"))
os.environ.setdefault("CODEX_MODEL", "gpt-6.2-sol")
os.environ.setdefault("CODEX_EFFORT", "medium")


def codex():
    """Codex helpers shared with the Tripo batch (art/tripo/pipeline.py in the main checkout)"""
    import importlib.util
    for base in (os.path.join(ROOT, "art", "tripo"), r"C:\Projekte\dungeon-defender\art\tripo"):
        path = os.path.join(base, "pipeline.py")
        if os.path.exists(path):
            sys.path.insert(0, base)
            spec = importlib.util.spec_from_file_location("tripo_pipeline", path)
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            return mod
    raise SystemExit("art/tripo/pipeline.py not found")


def arg(flag, default=None):
    return sys.argv[sys.argv.index(flag) + 1] if flag in sys.argv else default


JUDGE = """You are a harsh, independent art director for stylised fantasy games (references for the bar: Dungeon
Defenders, Kingdom Rush, Orcs Must Die, the best hand-painted Roblox games). The player is a 9-13 year old on a phone.

The {n} attached pictures are phone screenshots of ONE battle map of a Roblox tower defence game, in this order:
{listing}
Enemies walk a single road (the lane) from a gate to a portal; the player builds defenders beside it. Ignore the UI
buttons and text; judge the WORLD: how beautiful and finished the map looks.

Score each aspect 1-10 (10 = a shipped, loved, hand-crafted game world; 5 = an average Roblox tower defence map;
3 = unfinished or generic). Be strict and use the whole scale.
- ground: ground and road surfaces (paint, variety, transitions, no flat plastic look)
- landmarks: set pieces and architecture (memorable, crafted, belong to the place)
- edges: the map's edges and backdrop (does the world continue convincingly beyond the playfield; sky)
- foliage_props: trees, plants, rocks and small props (shape, density, grouped with a reason)
- light: light and atmosphere (direction, depth, haze, mood, warm/cool)
- colour: colour harmony (one palette, values that separate road, ground and things)
- readability: on a phone the lane, the monsters and the defenders still read at a glance
- overall: how beautiful the map is as a whole (the weakest part pulls it down)

Answer with ONE JSON object and nothing else:
{{"scores": {{"ground": n, "landmarks": n, "edges": n, "foliage_props": n, "light": n, "colour": n,
"readability": n, "overall": n}},
"weakest": "the single aspect that most drags the map down",
"flaws": ["the 5 biggest visual flaws, each naming where in which picture"],
"fixes": ["5 concrete art changes that would raise it most, biggest first"]}}
Do not open or run anything; answer from the pictures."""


def stills(take, map_id):
    found = []
    for view, label in VIEWS:
        p = os.path.join(IMG, f"{take}-{map_id}-{view}.jpg")
        if os.path.exists(p):
            found.append((view, label, p))
    return found


def sheet(take, map_id, shots, scores=None):
    w = 640
    ims = []
    for view, label, p in shots:
        im = Image.open(p).convert("RGB")
        im = im.resize((w, int(im.height * w / im.width)), Image.LANCZOS)
        ImageDraw.Draw(im).text((10, 8), label, fill=(255, 255, 255), stroke_width=2, stroke_fill=(0, 0, 0),
                                font=ImageFont.truetype("arial.ttf", 22))
        ims.append(im)
    h = max(i.height for i in ims)
    rows = (len(ims) + 2) // 3
    s = Image.new("RGB", (3 * w, rows * h + (70 if scores else 0)), (24, 22, 20))
    for i, im in enumerate(ims):
        s.paste(im, ((i % 3) * w, (i // 3) * h))
    if scores:
        text = f"{NAMES[map_id]} ({take}): " + "  ".join(f"{k} {v:.1f}" for k, v in scores.items())
        ImageDraw.Draw(s).text((14, rows * h + 20), text, fill=(240, 230, 200), font=ImageFont.truetype("arial.ttf", 24))
    path = os.path.join(OUT, f"{take}-{map_id}-sheet.jpg")
    s.save(path, quality=88)
    return path


def parse(text):
    m = re.search(r"\{.*\}", text, re.S)
    return json.loads(m.group(0))


def cmd_judge(take):
    pipe = codex()
    runs = int(arg("--runs", "2"))
    only = arg("--only")
    os.makedirs(OUT, exist_ok=True)
    result_path = os.path.join(OUT, take + ".json")
    result = json.load(open(result_path)) if os.path.exists(result_path) else {}
    for map_id in MAPS:
        if only and map_id != only:
            continue
        shots = stills(take, map_id)
        if not shots:
            print("no stills for", map_id)
            continue
        listing = "\n".join(f"  picture {i + 1}: {label}" for i, (_, label, _) in enumerate(shots))
        answers = []
        for r in range(runs):
            model, text = pipe.codex_text(JUDGE.format(n=len(shots), listing=listing), [p for _, _, p in shots], pipe.JUDGE_MODEL)
            try:
                a = parse(text)
            except Exception:
                print("unreadable answer:", text[:400])
                continue
            a["model"] = model
            answers.append(a)
            print(map_id, "run", r + 1, model, a["scores"])
        if not answers:
            continue
        mean = {k: statistics.mean(float(a["scores"][k]) for a in answers) for k in ASPECTS}
        grade = min(mean.values())
        result[map_id] = {"mean": mean, "grade": grade, "answers": answers, "effort": pipe.EFFORT,
                          "stills": [os.path.basename(p) for _, _, p in shots]}
        sheet(take, map_id, shots, mean)
    json.dump(result, open(result_path, "w"), indent=1)
    with open(os.path.join(OUT, "scores.md"), "a", encoding="utf-8") as f:
        f.write(f"\n## {take} ({time.strftime('%Y-%m-%d %H:%M')}, blind Codex judge, "
                f"{next(iter(result.values()))['answers'][0]['model']} {pipe.EFFORT}, mean of {runs} runs)\n\n")
        f.write("| Map | " + " | ".join(ASPECTS) + " | grade (weakest) |\n|---|" + "---|" * (len(ASPECTS) + 1) + "\n")
        for map_id, r in result.items():
            f.write(f"| {NAMES[map_id]} | " + " | ".join(f"{r['mean'][k]:.1f}" for k in ASPECTS) + f" | **{r['grade']:.1f}** |\n")
        f.write("\n")
        for map_id, r in result.items():
            a = r["answers"][0]
            f.write(f"**{NAMES[map_id]}**, weakest: {a.get('weakest')}\n")
            for flaw in a.get("flaws", [])[:5]:
                f.write(f"- flaw: {flaw}\n")
            for fix in a.get("fixes", [])[:5]:
                f.write(f"- fix: {fix}\n")
            f.write("\n")


PAINT = """The attached picture is a phone screenshot of the {name} battle map of our Roblox tower defence game for
9-13 year olds ({view}). Enemies walk the road (the lane) from a gate to a portal; players build defenders beside it.

Use your image generation tool to paint over it the BEAUTIFUL version of this exact view: the target our 3D map should
reach. Keep the same camera, framing and layout: the road in the same place and the same width, the raised ground,
water/lava/canals, bridges, walls and buildings where they are, the characters where they are. Then make it
gorgeous in a rich hand-painted stylised fantasy look like the best tower defence worlds (Dungeon Defenders, Kingdom
Rush): soft painterly shading, chunky readable shapes, warm light from the top-left with violet-blue shade, depth and
gentle haze, a world that continues convincingly past the edges.
What this map should feel like: {brief}
Rules: the road must stay clearly readable and free of clutter, and the open ground beside it stays open (it is
where defenders are built); decoration masses at edges, banks and set pieces, grouped with a reason, never scattered;
no text, no UI, no glow effects over the road; an original world (no copy of any existing game's places).
Save the image as {out} in the current folder. Reply only with the file path."""

BRIEFS = {
    "CursedForest": "a haunted but friendly forest valley at golden afternoon: twisted old trees with characterful "
                    "trunks and painted crowns, mossy rock clusters, a few leaning gravestones and old fences by the "
                    "chapel, mushrooms in rings, the witchwater river with reeds, the ruined keep with an old tree "
                    "grown through it, soft green-gold light, purple shadows",
    "MagmaFortress": "a dwarven fortress in a volcano crater: dark basalt spires and cliffs, glowing lava falls into the "
                     "lava river, heavy fortress walls with chains and banners, a forge with a glowing mouth, warm "
                     "braziers, readable lighter paving on the courts, embers in the air far from the road",
    "CrystalCaves": "a magical crystal mine cave: big cyan and violet crystal clusters along the cave walls, "
                    "stalagmites, wooden mine supports, rails with a mine cart, a timber hoist on the loading "
                    "platform, glowing canals, paler stone floors that read as usable, soft cool light with warm "
                    "lantern accents",
}


def cmd_paint(take):
    pipe = codex()
    only = arg("--only")
    views = arg("--views", "hero,overview").split(",")
    labels = dict(VIEWS)
    os.makedirs(OUT, exist_ok=True)
    for map_id in MAPS:
        if only and map_id != only:
            continue
        for view in views:
            src = os.path.join(IMG, f"{take}-{map_id}-{view}.jpg")
            if not os.path.exists(src):
                print("missing", src)
                continue
            name = f"target-{map_id}-{view}.png"  # (saved as .jpg after painting)
            model = pipe.codex_image(PAINT.format(name=NAMES[map_id], view=labels.get(view, view), brief=BRIEFS[map_id], out=name),
                                     [src], os.path.join(OUT, name), OUT)
            print("painted", name, "by", model, pipe.EFFORT)
            with open(os.path.join(OUT, "log.md"), "a", encoding="utf-8") as f:
                f.write(f"- {time.strftime('%Y-%m-%d %H:%M')} {name} painted by {model} ({pipe.EFFORT}) over {os.path.basename(src)}\n")


if __name__ == "__main__":
    {"judge": cmd_judge, "paint": cmd_paint}[sys.argv[1]](sys.argv[2])
