"""Tripo map models (Lemp 2026-12-08: "Use tripo to create map models if you can not make it with code to a high
rating"; picked "test 2 models first": Magma basalt spires and a Caves crystal cluster; if they win, the other 14).

  python art/tripo_maps/maps.py hero  <id>              Codex paints the hero painting (style refs: the map's target
                                                        painting and the game's existing art)
  python art/tripo_maps/maps.py views <id> [note]       Codex paints the 2x2 front/right/back/left sheet -> view_*.png
  python art/tripo_maps/maps.py post  <id> <glb> <label>
        GLB -> kit form (game/<label>.fbx, 1024 paint), phone stand-ins, 16-frame turntables, compare sheet, blind
        Codex judge 3 times against the piece it replaces (the live model, rendered the same way). Keeps it only if it
        wins. Result: <id>/<label>_result.json, a line in RESULTS.md.

The Tripo steps (upload the views, multiview_to_model HD v3.5, download) run through the tripo MCP (account 1:
account 2 is out of credits). The Codex helpers, the kit conversion and the renders are the Tripo batch's
(art/tripo/pipeline.py on the Tripo remake thread's branch, read from the main checkout until that merges).
Codex: gpt-6.2-sol at medium effort."""
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import time
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
BATCH = r"C:\Projekte\dungeon-defender\art\tripo"
os.environ.setdefault("CODEX_MODEL", "gpt-6.2-sol")
os.environ.setdefault("CODEX_EFFORT", "medium")
sys.path.insert(0, BATCH)
_spec = importlib.util.spec_from_file_location("tripo_pipeline", os.path.join(BATCH, "pipeline.py"))
P = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(P)

BEAUTY = os.path.join(ROOT, "reviews", "maps", "beauty")
BL = os.path.join(ROOT, "art", "blender")

ITEMS = {
    "magma_spires": dict(
        what="a cluster of basalt rock spires for a volcanic fortress map",
        brief="three to five tall columnar basalt spires of different heights growing together from one rocky base, "
              "dark warm-grey basalt with chunky hexagonal column facets and broken flat tops, a few thin glowing "
              "orange lava cracks low down near the base, pale ash dust settled on the ledges; the tallest about "
              "twice the height of the shortest; a bold jagged silhouette",
        refs=[os.path.join(BEAUTY, "target-MagmaFortress-hero.jpg"), os.path.join(BEAUTY, "target-MagmaFortress-overview.jpg")],
        height=20.0, map="Magma Fortress (a dwarven fortress in a volcano crater)",
        job="massed in groups on the crater's rocky rise round the battlefield, the backdrop the player sees at the field's edge",
        live=("tree_dead", [os.path.join(BL, "tree_dead.py")]), replaces="the dead trees on the crater's rise"),
    "cave_crystals": dict(
        what="a big cluster of magic crystals for a crystal mine cave map",
        brief="a cluster of large six-sided crystals, cyan-blue and violet, growing at different angles out of a chunk "
              "of purple-grey cave rock; one tall central crystal and six to eight smaller ones fanning out; the "
              "crystals glow softly from inside with lighter tips and painted facets; chunky and readable",
        refs=[os.path.join(BEAUTY, "target-CrystalCaves-hero.jpg"), os.path.join(BEAUTY, "target-CrystalCaves-overview.jpg")],
        height=12.0, map="Crystal Caves (a magical crystal mine cave)",
        job="massed in clumps at the cave wall's foot and where the glowing canals rise, the cave's signature decoration",
        live=("crystal_cluster", [os.path.join(BL, "crystal_cluster.py")]), replaces="the code crystal cluster"),
}

# the other pieces of the plan (built after both tests won their blind judge, Lemp's pick 2026-12-08)
F = dict(refs=[os.path.join(BEAUTY, "target-CursedForest-hero.jpg"), os.path.join(BEAUTY, "target-CursedForest-overview.jpg")],
         map="Cursed Forest (a friendly haunted forest valley at golden afternoon)")
M = dict(refs=ITEMS["magma_spires"]["refs"], map=ITEMS["magma_spires"]["map"])
C = dict(refs=ITEMS["cave_crystals"]["refs"], map=ITEMS["cave_crystals"]["map"])
KD = os.path.join(BL, "keep_dressing.py")
KIT = os.path.join(BL, "map_kit.py")
ITEMS.update({
    "forest_rocks_a": dict(F, what="a mossy rock cluster for a forest map",
        brief="three to four rounded grey boulders of different sizes huddled together, thick soft green moss on their "
              "tops, a few ferns and tufts of grass at the foot, chunky painted facets",
        height=6.0, job="grouped at the foot of the valley's rock faces and beside the woods, never on open floor",
        replaces="the terrain's rock lumps"),
    "forest_rocks_b": dict(F, what="a tall mossy standing rock group for a forest map",
        brief="one tall leaning slab of grey rock with two low boulders at its foot, moss running down from its top, "
              "a little ivy and a clump of small mushrooms at the base",
        height=9.0, job="landmark rocks at the woods' edges and by the river's gorges", replaces="the terrain's rock lumps"),
    "forest_graves": dict(F, what="a small group of old gravestones with a short iron fence for a friendly haunted forest chapel",
        brief="three leaning weathered stone gravestones of different shapes (rounded, cross, pointed) on a low grassy mound, "
              "a short section of black wrought-iron fence with a little gate behind them, moss and a few purple flowers; "
              "spooky-cute, not scary",
        height=5.0, job="beside the ruined chapel's yard, against its wall", replaces="nothing (new)"),
    "forest_mushrooms": dict(F, what="a cluster of giant magic mushrooms for a friendly haunted forest",
        brief="one big red-capped mushroom with cream spots and two smaller violet-capped ones leaning around it, thick "
              "pale stems, a soft glow under the caps, a mossy root clump at the foot",
        height=7.0, job="at the standing stones' ring and the woods' edges",
        live=("keep_field_mushrooms", [KD, "field_mushrooms"]), replaces="the small field mushrooms"),
    "forest_lantern": dict(F, what="a forest lantern post for a friendly haunted forest road",
        brief="a crooked wooden post made from a twisted branch, an iron arm with a hanging lantern with warm glass, "
              "a little moss and a coil of ivy, a small stone footing; chunky, not thin",
        height=7.0, job="in a rhythm along the road's edge, lighting the way", live=("keep_lantern", [KD, "lantern"]),
        replaces="the thin lamp posts"),
    "magma_spires_b": dict(M, what="a single leaning basalt spire with a lava crack for a volcanic fortress map",
        brief="one tall leaning column of dark basalt with an oblique broken top and a chipped shoulder, a short stump "
              "at its foot, one clean branching glowing orange fissure running a third of the way up its side, ash on "
              "the ledges",
        height=22.0, job=ITEMS["magma_spires"]["job"], live=ITEMS["magma_spires"]["live"], replaces="the dead trees"),
    "magma_forge": dict(M, what="a dwarven forge furnace for a volcanic fortress",
        brief="a massive squat stone and iron furnace with a big arched glowing fire mouth, a tall chimney, heavy iron "
              "bands and rivets, an anvil and a quench trough at its side, a lava channel running out of a spout at "
              "its foot",
        height=16.0, job="the furnace court's landmark at its north end, its slag run flowing to the river",
        live=("furnace", [KIT, "furnace", "magma"]), replaces="the code furnace"),
    "magma_wall": dict(M, what="a section of dwarven fortress wall with a banner and chains for a volcanic crater",
        brief="a straight section of heavy dark stone fortress wall with crenellations, a buttress at each end, a hanging "
              "red banner with a simple gold hammer emblem in the middle, two big iron chains draped between iron rings, "
              "a small brazier on top",
        height=16.0, job="repeated along the crater rim behind the battlefield, the fortress the map is named for",
        live=("wall", [KIT, "wall", "magma"]), replaces="the code curtain wall"),
    "magma_brazier": dict(M, what="a stone brazier on a plinth for a volcanic fortress road",
        brief="a squat carved stone plinth with an iron fire bowl on top full of glowing coals and a small flame, iron "
              "bands, four short feet; chunky",
        height=6.0, job="flanking gates and lighting the road in a rhythm", live=("set", [KIT, "set", "magma"]),
        replaces="the code fire brazier"),
    "cave_crystals_b": dict(C, what="a low wide cluster of magic crystals for a crystal mine cave",
        brief="a low, wide spray of medium cyan and violet six-sided crystals with two offset tips, fanning out "
              "sideways from a shallow uneven slab of dark purple-grey rock; softly glowing, painted facets",
        height=7.0, job=ITEMS["cave_crystals"]["job"], live=ITEMS["cave_crystals"]["live"], replaces="the code crystal cluster"),
    "cave_stalagmites": dict(C, what="a cluster of stalagmites for a crystal mine cave",
        brief="three to five tapering rock stalagmites of different heights rising from one base, purple-grey cave "
              "rock with pale mineral bands, a few tiny cyan crystals at the foot",
        height=12.0, job="massed at the cave wall's foot and in the dead-end pocket", replaces="nothing (new)"),
    "cave_timbers": dict(C, what="a wooden mine tunnel mouth for a crystal mine cave",
        brief="a sturdy mine tunnel entrance: two thick timber posts and a cross beam with braces, a rough rock arch "
              "around it, a dark opening, a short piece of rail leading in and a hanging lantern",
        height=14.0, job="set into the cave wall where the tunnels come in, framing the enemy entrance", replaces="nothing (new)"),
    "cave_lantern": dict(C, what="a miner's lantern post for a crystal mine cave",
        brief="a stout timber post with a crossbar, an iron miner's lantern hanging from it with warm amber glass, a "
              "coil of rope, a small rock footing",
        height=7.0, job="in a rhythm along the road through the cave, warm pools of light", live=("keep_lantern", [KD, "lantern"]),
        replaces="the thin lamp posts"),
    # round 8 (2026-12-10): one big backdrop landmark per map. The blind judge holds every map at "edges" and on Magma
    # now asks for "a clear cliff silhouette or distant architecture"; seen far off from the run camera and the overview
    "magma_volcano": dict(M, what="a distant volcano with a dwarven fortress keep on its shoulder for a volcanic crater map",
        brief="a broad cone of dark basalt rising to a broken smoking crater, one bright orange lava fall pouring down a "
              "notch in its rim into a glowing pool, and on its lower shoulder a tall square dwarven keep of dark stone "
              "with a pointed roof, a red banner and lit windows, a stair of walls climbing to it; big simple masses, a "
              "silhouette that reads from far away",
        height=90.0, job="one landmark on the horizon beyond the crater rim, framed by the rim's gap where the run camera looks",
        replaces="nothing (new)"),
    "forest_keep": dict(F, what="a ruined castle keep on a wooded hill for a friendly haunted forest valley",
        brief="a rounded green hill with a few big oak crowns on its slopes, crowned by a ruined stone keep: one tall "
              "round tower with a broken top and a crooked pointed roof, a lower square hall with empty arched windows, "
              "a crumbling curtain wall, ivy, a faint violet glow in one window; big simple masses that read from far away",
        height=70.0, job="one landmark on the far hills beyond the valley, seen past the treeline",
        replaces="nothing (new)"),
    "cave_geode": dict(C, what="a giant crystal geode arch for a crystal mine cave",
        brief="a huge arch of purple-grey cave rock split open like a geode, its inside lined with big cyan and violet "
              "crystals glowing softly, three giant crystals spearing up from its top, mine timbers propping one side, "
              "a small lantern; big simple masses that read from far away",
        height=60.0, job="one landmark rising from the cave wall beyond the field, the cave's centrepiece in the distance",
        replaces="nothing (new)"),
    # round 11 (2026-12-10, Lemp: "tripo edges go"): rim pieces for the rise behind the lanes, the "edges" aspect that
    # holds every map's grade. The code versions (round 10) stopped at 4.9; the Tripo landmarks reached 6.3-6.5
    "magma_cliff": dict(M, what="a stepped basalt cliff block for the rim of a volcanic crater",
        brief="a long, chunky cliff of dark plum-grey basalt about twice as long as it is high, made of a few broad "
              "hexagonal columns stepping down in two or three terraces like giant stairs, each column top a flat "
              "clean facet with pale ash dust; two thin branching glowing orange lava seams running down the front "
              "face into the base; a few fallen column chunks at its foot; flat top on the highest terrace; bold "
              "simple masses with crisp painted edge highlights, not a bundle of thin posts",
        height=16.0, job="in groups with gaps on the sloping rise just outside the battlefield, so the crater's edge "
              "reads as a crafted cliff wall from the phone battle camera and the overview",
        replaces="nothing (new)"),
    "forest_outcrop": dict(F, what="a mossy rock outcrop with an old tree root for a friendly forest valley",
        brief="a low, wide outcrop of three or four big rounded grey-blue boulders huddled together, the biggest one "
              "with a flat slanting top, thick soft bright green moss caps draped over their tops, one thick old "
              "gnarled tree root snaking over the stones and into the ground, a fan of ferns and two small "
              "red-capped mushrooms at its foot; about twice as wide as it is high; big clean painted planes, "
              "no busy cobblestone texture",
        height=8.0, job="in groups with gaps on the sloping rise just outside the battlefield, so the valley's edge "
              "reads as a crafted landscape from the phone battle camera and the overview",
        replaces="nothing (new)"),
})


def folder(id):
    d = os.path.join(HERE, id)
    os.makedirs(d, exist_ok=True)
    return d


def log(id, line):
    with open(os.path.join(folder(id), "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- {time.strftime('%Y-%m-%d %H:%M')} {line}\n")
    print(line)


HERO = """Pictures 1-{n} show the world of our friendly hand-painted fantasy tower defence game for 9-13 year olds.
Match their look exactly: soft painterly shading, chunky readable shapes, warm saturated colours, light from the
top-left with a gentle rim light, clean stylised forms (not photo-real, not glossy plastic, no thin fiddly parts).

Use your image generation tool to paint ONE new square concept painting in that same style of: {what}.
Design: {brief}
Rules: an original design; one object, centred, whole object in frame with a margin, three-quarter front view from
slightly above, plain white background, no ground plane, no shadow, no text, nothing floating, a bold silhouette that
reads at phone size. It is a single map prop that will be built as a 3D model.
Save the image as hero.png in the current folder. Reply only with the file path."""


def cmd_hero(id):
    it = ITEMS[id]
    d = folder(id)
    model = P.codex_image(HERO.format(n=len(it["refs"]), what=it["what"], brief=it["brief"]), it["refs"],
                          os.path.join(d, "hero.png"), d)
    log(id, f"hero painting by {model} ({P.EFFORT})")


def cmd_views(id, note=""):
    it = ITEMS[id]
    d = folder(id)
    extra = "- it stands on a flat base: the bottom is a flat cut, the same in all four panels\n" + (f"- {note}\n" if note else "")
    model = P.codex_image(P.VIEWS.format(what=it["what"], noun="object", bg=P.BG, pose="", extra=extra),
                          [os.path.join(d, "hero.png")], os.path.join(d, "views_sheet.png"), d)
    P.crop_views(d)
    size = "%dx%d" % Image.open(os.path.join(d, "views_sheet.png")).size
    log(id, f"views sheet by {model} ({P.EFFORT}), 1 Codex call, {size}" + (f" (note: {note})" if note else ""))


def live_fbx(id):
    if not ITEMS[id].get("live"):
        return None
    name, script = ITEMS[id]["live"]
    out = os.path.join(folder(id), "work", name + "_live.fbx")
    if not os.path.exists(out):
        os.makedirs(os.path.dirname(out), exist_ok=True)
        subprocess.run([P.BLENDER, "-b", "-P", script[0], "--", out] + script[1:], capture_output=True)
    return out if os.path.exists(out) else None


JUDGE = """You are a harsh, independent art director for stylised hand-painted fantasy games (Roblox, for 9-13 year
olds, played on phones). Two 3D props for the {map} battle map, A and B, each shown twice: at phone size from the
game's camera, and from 16 sides. They fill the same job on the map: {job}.
Pictures: 1 = A at phone size, 2 = A from 16 sides, 3 = B at phone size, 4 = B from 16 sides.
For A and for B score 1-10: phone (reads clearly and attractively at phone size), shape (a strong, crafted
silhouette from every side, no broken or melted parts), paint (a clean hand-painted look, no blotchy or muddy
texture), fit (makes this map more beautiful). Then say which is better overall and its 3 biggest flaws with a
concrete fix each.
Answer ONLY with JSON: {{"A":{{"phone":n,"shape":n,"paint":n,"fit":n}},"B":{{...}},"better":"A"|"B","flaws":["..."]}}"""
JKEYS = ("phone", "shape", "paint", "fit")


def judge(id, new, live, runs=3):
    """blind A/B of the Tripo piece against the piece it replaces, coin flip each run"""
    import random
    import statistics
    it = ITEMS[id]
    scores = {"tripo": [], "live": []}
    flaws, who = [], set()
    for _ in range(runs):
        flip = random.random() < 0.5
        a, b = (new, live) if flip else (live, new)
        m, text = P.codex_text(JUDGE.format(map=it["map"], job=it["job"]), [P.flat(a[0]), a[1], P.flat(b[0]), b[1]], P.JUDGE_MODEL)
        j = P.parse_json(text)
        t, l = (j["A"], j["B"]) if flip else (j["B"], j["A"])
        scores["tripo"].append(t)
        scores["live"].append(l)
        if (j.get("better") == "A") == flip:
            flaws += j.get("flaws", [])
        who.add(m)
    mean = {k: {s: round(statistics.mean(float(r[s]) for r in v), 1) for s in JKEYS} for k, v in scores.items()}
    return mean, flaws, sorted(who)


ALONE = """You are a harsh, independent art director for stylised hand-painted fantasy games (Roblox, for 9-13 year
olds, played on phones). Picture 1 is the concept painting of a new prop for the {map} battle map: {what}. Its job:
{job}. Picture 2 is the 3D model at phone size from the game's camera, picture 3 the model from 16 sides.
Score the MODEL 1-10: phone (reads clearly and attractively at phone size), shape (a strong, crafted silhouette from
every side, true to the painting, no broken or melted parts), paint (a clean hand-painted look, no blotchy or muddy
texture), fit (makes this map more beautiful). 7 = good enough to ship in a polished game. Then its 3 biggest flaws
with a concrete fix each.
Answer ONLY with JSON: {{"M":{{"phone":n,"shape":n,"paint":n,"fit":n}},"flaws":["..."]}}"""


def judge_alone(id, painting, new, runs=3):
    import statistics
    it = ITEMS[id]
    rows, flaws, who = [], [], set()
    for _ in range(runs):
        m, text = P.codex_text(ALONE.format(map=it["map"], what=it["what"], job=it["job"]), [painting, P.flat(new[0]), new[1]], P.JUDGE_MODEL)
        j = P.parse_json(text)
        rows.append(j["M"])
        flaws += j.get("flaws", [])
        who.add(m)
    return {"tripo": {s: round(statistics.mean(float(r[s]) for r in rows), 1) for s in JKEYS}}, flaws, sorted(who)


def cmd_post(id, glb, label):
    it = dict(ITEMS[id])
    it["painting"] = os.path.join(folder(id), "hero.png")
    d = folder(id)
    game = os.path.join(d, "game")
    os.makedirs(game, exist_ok=True)
    r = subprocess.run([P.BLENDER, "-b", "-P", os.path.join(BATCH, "ballista_l3", "glb_to_kit.py"), "--", glb, game, label,
                        str(it["height"]), os.environ.get("TRIPO_TURN", "-90")], capture_output=True, text=True, errors="ignore")
    kit = [l for l in r.stdout.splitlines() if l.startswith("KIT")]
    if not kit:
        raise SystemExit("glb_to_kit failed:\n" + r.stdout[-1500:] + r.stderr[-800:])
    fbx = os.path.join(game, label + ".fbx")
    from PIL import Image
    Image.open(os.path.join(game, label + "_paint.png")).resize((1024, 1024), Image.LANCZOS).save(
        os.path.join(game, label + "_paint_1024.png"))
    t = P.render(fbx, d, label)
    lf = live_fbx(id)
    live = P.render(lf, d, "live") if lf else None
    P.compare_sheet(d, label, it["painting"], [("live", live and live[360]), (label, t[360])],
                    os.path.join(d, f"{label}_compare.png"))
    import re
    tri = int(re.search(r"tris (\d+)", kit[0]).group(1))
    new = (t[360], os.path.join(d, f"{label}_turntable16_paint.png"))
    if os.environ.get("JUDGE") == "claude":
        # (Lemp 2026-12-17: Codex only paints; Claude judges blind from these renders (art/plaza/judge/blind.py))
        log(id, f"post {label}: {tri} tris, renders only (judged by Claude)")
        return
    if live:
        mean, flaws, who = judge(id, new, (live[360], os.path.join(d, "live_turntable16_paint.png")))
        keep = sum(mean["tripo"].values()) > sum(mean["live"].values())
    else:
        # a new piece (nothing in the game does its job yet): kept at 7 or better on average, the ship bar
        mean, flaws, who = judge_alone(id, it["painting"], new)
        keep = sum(mean["tripo"].values()) / 4 >= 7
    res = dict(id=id, label=label, tris=tri, scores=mean, judge=who, effort=P.EFFORT, flaws=flaws[:6], keep=keep,
               replaces=it["replaces"])
    json.dump(res, open(os.path.join(d, f"{label}_result.json"), "w"), indent=1)
    line = (f"| {id} | {label} | {tri} | " + " / ".join(str(mean["tripo"][k]) for k in JKEYS) + " | " +
            (" / ".join(str(mean["live"][k]) for k in JKEYS) if "live" in mean else "new piece") + f" | {'yes' if keep else 'no'} |")
    with open(os.path.join(HERE, "RESULTS.md"), "a", encoding="utf-8") as f:
        f.write(line + "\n")
    log(id, f"post {label}: {tri} tris, judge {who} {P.EFFORT}: {mean}, keep={keep}")
    print(json.dumps(res, indent=1))


if __name__ == "__main__":
    c = sys.argv[1]
    if c == "hero":
        cmd_hero(sys.argv[2])
    elif c == "views":
        cmd_views(sys.argv[2], " ".join(sys.argv[3:]))
    elif c == "post":
        cmd_post(sys.argv[2], sys.argv[3], sys.argv[4])
