"""Trading Plaza models, look B "Harbour Bazaar" (Lemp 2026-12-11: "yes take B"; painting art/plaza/harbour/concept.png).
Same workflow as the map pieces (art/tripo_maps/maps.py): Codex paints a hero painting and four views, Tripo builds the
model (MCP tripo2 = account 2 first, tripo = account 1 when it runs out), then `post` makes the game kit and the blind
Codex judge scores it alone against its painting (kept at 7+ on average).

  python art/plaza/plaza.py hero  <id>|all
  python art/plaza/plaza.py views <id>|all [note]
  python art/plaza/plaza.py post  <id> <glb> <label>
Codex: gpt-6.2-sol at medium effort (the log names the model).
"""
import importlib.util
import os
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
_spec = importlib.util.spec_from_file_location("tripo_maps", os.path.join(ROOT, "art", "tripo_maps", "maps.py"))
M = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(M)

REFS = [os.path.join(HERE, "harbour", "concept.png"), os.path.join(ROOT, "reviews", "hub", "keep-seven-phone.png")]
WHERE = "the Trading Plaza (a sunny harbour bazaar on a turquoise lake, a social hub where players meet and trade)"


def item(what, brief, height, job):
    return dict(what=what, brief=brief, height=height, job=job, refs=REFS, map=WHERE, live=None,
                replaces="nothing (new)")


ITEMS = {
    "plaza_ship": item(
        "a moored merchant galleon players can walk onto, the landmark of a harbour bazaar",
        "a chunky friendly wooden merchant galleon like the one in picture 1: warm brown hull with gold trim and a row "
        "of round lit windows, two masts with big patched cream-and-red striped sails and small red pennants, a raised "
        "stern deck with a lantern, a wide flat open main deck with a few crates and barrels at its rail, a broad "
        "plank gangplank with rope rails leading down from the side; side-on three-quarter view showing the gangplank "
        "side; the hull bottom cut flat at the waterline",
        40.0, "the landmark in the lake at the plaza's north edge; players walk up the gangplank onto its deck"),
    "plaza_lighthouse": item(
        "a short round harbour lighthouse",
        "a stout round sandstone-block lighthouse like the one in picture 1, about three times as tall as it is wide, "
        "on a square stone pier base with a couple of barrels; a wooden door at the bottom, two small arched windows, "
        "a brass gallery rail at the top and a glowing brass lantern room with a gold domed cap and finial",
        30.0, "a second landmark at the plaza's north-east corner where the boardwalk meets the lake"),
    "plaza_stall": item(
        "a harbour market stall with a striped canvas awning",
        "an open wooden market stall like those in picture 1: a sturdy plank counter on a sandstone-block base, four "
        "wooden posts, a scalloped striped canvas awning (cream and teal stripes), a small hanging lantern at one "
        "corner, an empty display shelf behind the counter and a couple of crates at its side; open at the front so a "
        "player can stand behind the counter; the goods shelf is empty (the game puts the seller's items on it)",
        11.0, "one of twelve stalls along the boardwalk edges that players claim to show their best items"),
    "plaza_counter": item(
        "a two-sided wooden trade counter",
        "a low sturdy wooden trading counter about waist high, longer than it is deep, with a small brass balance "
        "scale in the middle of its top and a red cloth runner, sandstone-block ends and rope-wrapped corner posts; "
        "the same from both long sides so two players can stand face to face across it",
        4.5, "four counters on the open boardwalk where two players stand face to face to trade"),
    "plaza_gate": item(
        "a stone harbour gate with two small towers",
        "a sandstone arched gateway like the one in picture 1: a wide round arch (big enough for players to walk "
        "through) between two short round towers with purple tiled conical roofs and gold finials, warm lit windows, "
        "heavy wooden doors standing open against the inner walls, a few climbing vines",
        24.0, "the way home: the gate on the plaza's east side that leads back to the Outpost"),
    "plaza_lectern": item(
        "a wooden book lectern holding a big collection book",
        "a carved wooden lectern on a sandstone base holding a big open storybook with a gold-cornered cover and a "
        "ribbon bookmark, a small brass lantern hanging from a hook at its side",
        6.0, "near the spawn: players open the Collection Book here"),
    "plaza_board": item(
        "a wooden trade notice board",
        "a wide wooden notice board on two thick posts with a small shingled roof, a few blank cream parchment notes "
        "pinned to it (no writing), a rope-wrapped post foot and a little brass bell hanging at one side",
        9.0, "near the spawn: players open the Trade screen here"),
    "plaza_lantern": item(
        "a harbour rope post with a hanging lantern",
        "a thick wooden mooring post wrapped with coils of rope, with a curved iron arm at the top holding a warm "
        "glowing brass lantern; on a small sandstone foot",
        9.0, "lantern posts along the boardwalk's water edge"),
    "plaza_crates": item(
        "a pile of harbour cargo: crates, barrels and a rope coil",
        "two stacked wooden crates with iron corners, two barrels (one standing, one on its side) and a coil of thick "
        "rope, grouped tightly together on one footprint",
        5.0, "small cargo piles at the boardwalk edges and on the pier"),
}

M.HERE = HERE
M.ITEMS = ITEMS
M.ALONE = """You are a harsh, independent art director for stylised hand-painted fantasy games (Roblox, for 9-13 year
olds, played on phones). Picture 1 is the concept painting of a new prop for {map}: {what}. Its job: {job}.
Picture 2 is the 3D model at phone size from the game's camera, picture 3 the model from 16 sides.
Score the MODEL 1-10: phone (reads clearly and attractively at phone size), shape (a strong, crafted silhouette from
every side, true to the painting, no broken or melted parts), paint (a clean hand-painted look, no blotchy or muddy
texture), fit (makes this place more beautiful). 7 = good enough to ship in a polished game. Then its 3 biggest flaws
with a concrete fix each.
Answer ONLY with JSON: {{"M":{{"phone":n,"shape":n,"paint":n,"fit":n}},"flaws":["..."]}}"""


def each(fn, ids, *extra):
    with ThreadPoolExecutor(min(5, len(ids))) as pool:
        list(pool.map(lambda i: fn(i, *extra), ids))


if __name__ == "__main__":
    cmd, target = sys.argv[1], sys.argv[2]
    ids = list(ITEMS) if target == "all" else target.split(",")
    if cmd == "hero":
        each(M.cmd_hero, ids)
    elif cmd == "views":
        each(M.cmd_views, ids, " ".join(sys.argv[3:]))
    elif cmd == "post":
        M.cmd_post(target, sys.argv[3], sys.argv[4])
