"""Second try at the weakest unit looks (Lemp 2026-12-16: "upload them now and then fix the weak ones"):
Blizzard Crystal and Piercer Ballista read like the plain Frost Crystal and Ballista at phone size (brown wood, same
colours); Volley Ranger 2 and 3 show orange tufts or flower pots where the quivers should be, and level 2 lost its crest.

Codex (pipeline.py's model, Sol at medium) repaints the four-view sheet with a fix brief; Tripo builds the model
(skin_tripo.sh, SKIN_DIR=units_v2); skin_game.py makes it game-ready with the live height, cut and muzzle. Claude scores
old and new blind from the phone run camera; a new look replaces the old one only if it scores higher.
  python art/tripo/unit_fix.py views <UnitId> [look..]     -> art/tripo/units_v2/<UnitId>/<look>/views_sheet.png
"""
import os
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pipeline  # noqa: E402
import skins  # noqa: E402

OUT = "units_v2"

_LEGEND = ("a LEGENDARY version of the same tower: polished warm gold trim on its edges, rims, bands and fittings, "
           "richer and grander materials, clean and splendid, still the same friendly hand-painted tower; ")

# unit -> (reference: "plain" = the plain tower's views, "unit" = the current unit look's views, brief)
FIX = {
    "BlizzardCrystal": ("plain", _LEGEND + (
        "the Blizzard Crystal. It must look CLEARLY DIFFERENT from the plain frost tower in the attached views even as a "
        "tiny picture on a phone: NO brown wood anywhere. The whole base is WHITE: white snow-marble and frosted white "
        "stone blocks with polished gold bands and gold corner caps, thick rounded snow caps on every ledge, a big gold "
        "snowflake emblem on the front. The crystal is much brighter and bigger: brilliant icy cyan-white with frosted "
        "white tips and sharp pointed facets, a crown of smaller white ice shards around its foot. Colours of the whole "
        "tower: white, icy cyan and gold only.")),
    "PiercerBallista": ("plain", _LEGEND + (
        "the Piercer Ballista, whose bolt pierces through a whole line of goblins. It must look CLEARLY DIFFERENT from "
        "the plain wooden ballista in the attached views even as a tiny picture on a phone: NO warm brown wood. The "
        "frame, stock and bow arms are dark blue-black steel plates with polished gold rims, rivets and caps; the "
        "bowstring a bright gold cord. The loaded bolt is long and bold: a crimson shaft with a huge gold spearhead "
        "that sticks out well in front. Small crimson pennant cloths with a gold spear mark hang on the base. Colours "
        "of the whole tower: dark steel, gold and crimson only.")),
    "VolleyRanger": ("unit", (
        "the SAME Volley Ranger tower as in the attached views (keep its roof, stone, colours and everything else), "
        "with these two fixes so they read at phone size: (1) the quivers: on the outside of the lookout's corner "
        "posts, tall upright brown leather quiver cases (tube-shaped, a dark strap and a gold rim at the mouth), each "
        "with a fan of clearly separate dark arrow shafts with orange fletching sticking out of the top - they must "
        "read as quivers full of arrows, never as orange tufts, plants or flower pots; nothing inside the open window "
        "band. (2) on the front wall just below the lookout, a BIG raised polished GOLD crest: a shield with a gold bow "
        "and three arrows, about a third of the tower's width, so it is the first thing you see on the front.")),
}


def ref(unit, look):
    kind, _ = FIX[unit]
    if kind == "unit":
        return os.path.join(HERE, "units", unit, look, "views_sheet.png")
    p = skins.TOWERS[look]
    return p if os.path.isabs(p) else os.path.join(HERE, p)


def paint(unit, look):
    d = os.path.join(HERE, OUT, unit, look)
    os.makedirs(d, exist_ok=True)
    if os.path.exists(os.path.join(d, "views_sheet.png")):
        return look, "kept"
    what = skins.WHAT[skins.kind(look)]
    try:
        model = pipeline.codex_image(skins.PROMPT.format(what=what, theme=FIX[unit][1], bg=pipeline.BG, note=""),
                                     [ref(unit, look)], os.path.join(d, "views_sheet.png"), d)
    except SystemExit as e:
        return look, "FAILED " + str(e)[:300]
    pipeline.crop_views(d)
    with open(os.path.join(d, "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- fix {unit}: views sheet by Codex {model} ({pipeline.EFFORT}) from "
                f"{os.path.relpath(ref(unit, look), HERE)}\n")
    return look, "painted by " + model


if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] != "views":
        sys.exit(__doc__)
    unit = sys.argv[2]
    import unit_looks
    looks = sys.argv[3:] or [t for t in unit_looks.LEVELS[unit_looks.BASE[unit]]]
    with ThreadPoolExecutor(3) as ex:
        for look, r in ex.map(lambda t: paint(unit, t), looks):
            print(unit, look, r, flush=True)
