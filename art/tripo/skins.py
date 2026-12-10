"""Tower skins (Lemp 2026-12-08: "make tower skins for each tower, at least 2 themed skins"). Per theme and tower level:
Codex (Sol, medium; pipeline.py's settings) repaints the tower's current four-view sheet in the theme, with the same
silhouette, footprint and weapon placement (so TowerLife's parts, muzzles and the mastery banner spots still fit), into
art/tripo/skins/<Theme>/<tower>/views_sheet.png + view_*.png. The Tripo multiview build and the game-ready steps
(tower_game.py) run after that, like the live towers.
  python art/tripo/skins.py views <Theme> [tower..]     paint the view sheets (all towers when none named)
  python art/tripo/skins.py sheet <Theme>               one contact sheet per theme: current look vs skin, per tower
"""
import os
import sys
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import pipeline  # noqa: E402

# skins/<Theme>/ by default; SKIN_DIR=units: the summoned units' own looks, units/<UnitId>/ (unit_looks.py)
SKIN_DIR = os.environ.get("SKIN_DIR", "skins")

M = os.path.join(ROOT, "art", "models")
# the current look's four-view sheet of every tower level (Tripo views where the Tripo model won, else the kit's views)
TOWERS = {
    "tower_ranger_l1": "tower_ranger_l1/views_sheet.png", "tower_ranger_l2": "tower_ranger_l2/views_sheet.png",
    "tower_ranger_l3": "tower_ranger_l3/views_sheet.png",
    "tower_ballista_l1": "tower_ballista_l1/views_sheet.png", "tower_ballista_l2": "tower_ballista_l2/views_sheet.png",
    "tower_ballista_l3": "ballista_l3/views_sheet.png",
    "tower_flame_l1": "tower_flame_l1/views_sheet.png", "tower_flame_l2": "tower_flame_l2/views_sheet.png",
    "tower_flame_l3": "tower_flame_l3/views_sheet.png",
    "tower_frost_l1": "tower_frost_l1/views_sheet.png", "tower_frost_l2": "tower_frost_l2/views_sheet.png",
    "tower_frost_l3": "tower_frost_l3/views_sheet.png",
    "tower_storm_l1": "tower_storm_l1/views_sheet.png", "tower_storm_l2": "tower_storm_l2/views_sheet.png",
    "tower_storm_l3": "tower_storm_l3/views_sheet.png",
    "tower_barricade_l1": M + "/tower_barricade_l1_views.png", "tower_barricade_l2": M + "/tower_barricade_l2_views.png",
    "tower_barricade_thorn": M + "/tower_barricade_thorn_views.png",
    "tower_barricade_root": M + "/tower_barricade_root_views.png",
}
WHAT = {
    "ranger": "an archer lookout tower (archers stand on the platform under the roof)",
    "ballista": "a ballista tower (the big crossbow on top turns and shoots bolts)",
    "flame": "a fire cannon tower (the cannon turret on top turns and shoots fire)",
    "frost": "a frost crystal tower (the crystal on top rises and glows when it shoots)",
    "storm": "a storm obelisk tower (lightning jumps from its top)",
    "barricade": "a low wooden path barricade that blocks enemies on the path",
}
THEMES = {
    "Frostfall": ("Frostfall Festival, a cosy winter holiday festival: thick soft snow caps on roofs and ledges, short "
                  "chunky icicles, warm strings of round fairy lights (warm yellow, red, green), small wrapped gift "
                  "boxes with ribbons at the base, gingerbread-style trim with white icing edges, candy-cane red and "
                  "white stripes on a few posts or the weapon, a little pine garland; wood stays warm and cosy"),
    "Scrapworks": ("Goblin Scrapworks, a funny junk-built goblin workshop: the same tower rebuilt from scavenged "
                   "scrap, dented copper pots and kettles, mismatched cogs, riveted iron patches, patched striped "
                   "cloth sails, bent nails, rope lashings, a teapot or pot as part of the weapon, crooked planks; "
                   "rusty orange, copper, olive green and patched cloth colours, playful not dirty"),
}
# the summoned units' own looks (Lemp 2026-12-10, "Big looks for top units"): a unit id is a theme too
from unit_looks import LOOKS as _UNIT_LOOKS  # noqa: E402
THEMES.update(_UNIT_LOOKS)

PROMPT = """The attached picture is a 2x2 sheet of four views (top-left FRONT, top-right RIGHT, bottom-left BACK,
bottom-right LEFT) of {what} for a friendly hand-painted fantasy tower defence game for kids.

Use your image generation tool to paint ONE new square image with the same 2x2 layout: the SAME tower from the same
four sides, re-themed as a cosmetic skin: {theme}.
Rules:
- keep the tower's silhouette, proportions, footprint, height and the position, size and direction of its weapon /
  crystal / platform exactly as in the attached views: only materials, colours, trim and small attached decorations
  change; decorations hug the surfaces, nothing sticks out far, nothing floats
- the moving top part (weapon, crystal, roof) stays a clearly separate chunk with a visible gap to the body
- the same chunky hand-painted painterly style and lighting as the attached views, bright readable colours at phone size
- orthographic-looking, camera level at mid height, same scale and ground line in all four panels, the whole tower in
  frame with a margin
- plain flat light-grey background ({bg}), no cast shadow, no ground plane beyond the tower's own base, no effects, no
  text, no labels, no panel borders
{note}Save the image as views_sheet.png in the current folder. Reply only with the file path."""


# an extra rule for a repaint (env SKIN_NOTE), e.g. what of the tower's identity must survive the theme
NOTE = ("- " + os.environ["SKIN_NOTE"] + "\n") if os.environ.get("SKIN_NOTE") else ""


def kind(t):
    return t.split("_")[1]


def paint(theme, t):
    d = os.path.join(HERE, SKIN_DIR, theme, t)
    os.makedirs(d, exist_ok=True)
    if os.path.exists(os.path.join(d, "views_sheet.png")):
        return t, "kept"
    ref = TOWERS[t] if os.path.isabs(TOWERS[t]) else os.path.join(HERE, TOWERS[t])
    try:
        model = pipeline.codex_image(PROMPT.format(what=WHAT[kind(t)], theme=THEMES[theme], bg=pipeline.BG,
                                                   note=NOTE), [ref],
                                     os.path.join(d, "views_sheet.png"), d)
    except SystemExit as e:
        return t, "FAILED " + str(e)[:200]
    pipeline.crop_views(d)
    with open(os.path.join(d, "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- skin {theme}: views sheet by {model} ({pipeline.EFFORT}) from {TOWERS[t]}"
                + (f" (note: {os.environ['SKIN_NOTE']})" if NOTE else "") + "\n")
    return t, "painted by " + model


def cmd_views(theme, names):
    names = names or list(TOWERS)
    with ThreadPoolExecutor(3) as ex:
        for t, r in ex.map(lambda t: paint(theme, t), names):
            print(t, r, flush=True)


def cmd_sheet(theme):
    rows = [t for t in TOWERS if os.path.exists(os.path.join(HERE, SKIN_DIR, theme, t, "views_sheet.png"))]
    W = 300
    im = Image.new("RGB", (W * 4, W * ((len(rows) + 1) // 2) + 40), "#D8D8D8")
    dr = ImageDraw.Draw(im)
    for i, t in enumerate(rows):
        x, y = (i % 2) * W * 2, (i // 2) * W
        ref = TOWERS[t] if os.path.isabs(TOWERS[t]) else os.path.join(HERE, TOWERS[t])
        a = Image.open(ref).convert("RGB")
        a = a.crop((0, 0, a.size[0] // 2, a.size[1] // 2)).resize((W, W))
        b = Image.open(os.path.join(HERE, SKIN_DIR, theme, t, "views_sheet.png")).convert("RGB")
        b = b.crop((0, 0, b.size[0] // 2, b.size[1] // 2)).resize((W, W))
        im.paste(a, (x, y))
        im.paste(b, (x + W, y))
        dr.text((x + 6, y + 6), t.replace("tower_", ""), fill="black")
    out = os.path.join(HERE, SKIN_DIR, theme, "views_overview.png")
    im.save(out)
    print(out)


if __name__ == "__main__":
    if sys.argv[1] == "views":
        cmd_views(sys.argv[2], sys.argv[3:])
    elif sys.argv[1] == "sheet":
        cmd_sheet(sys.argv[2])
