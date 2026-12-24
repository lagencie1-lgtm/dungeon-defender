"""The trials: can a weak asset get better without a new Tripo model? Every trial piece lives in tools/trials/<key>.fbx with
<key>_paint.png (nothing is uploaded, no live file is touched).
  python trials.py views <key>   python trials.py paint <key>   (views -> front painted -> sheet painted -> projected)"""
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import prop_paint as P  # noqa: E402

T = os.path.join(ROOT, "tools", "trials")
WHAT = {
    "well": ("a village water well with a shingled roof", "warm pale cut stone blocks with softly lit upper edges and darker "
             "joints, moss-green wooden shingles each with its own tone and a light lower edge, rich dark brown timber with broad "
             "painted grain, a tan rope, a wooden bucket with dark iron hoops, deep blue-green water with a soft light rim"),
    "coal": ("a low timber bunk heaped with coal and a shovel stuck in it", "blue-black lumps of coal with clear painted facets, "
             "light cool grey upper edges and deep dark gaps, warm brown planks with broad painted grain and worn light edges, a "
             "bright steel shovel blade, a honey-coloured handle"),
    "pad_crystal": ("a round paved platform of fitted stones in a crystal cave", "slate-violet paving stones, each one with its own "
                    "tone, a light lavender upper edge, a few painted cracks and dark deep joints, a paler middle stone, small "
                    "cyan crystals with light facets and darker violet feet"),
    "wall_crystal": ("a ruined wall run of a crystal cave", "slate-violet cut stone blocks, each one with its own tone, light "
                     "lavender upper edges, dark clear joints, a few painted cracks, bright cyan and violet crystals with light facets"),
    "stairs_magma": ("a short flight of basalt stairs with a side wall in a lava fortress", "dark basalt blocks, each with its own "
                     "tone, warm grey upper edges, deep joints with a faint ember red glow, clearly paler worn treads with a light front "
                     "edge, dark iron coping plates with rivets, a glowing orange lamp stone"),
    "tempest": ("a storm obelisk tower", "deep slate-blue roof panels with clean broad painted strokes and a few clear golden "
                "lightning marks, polished even gold rims with one light upper edge, pale warm stone blocks with dark joints, rich "
                "red-brown timber door, a turquoise crystal on the top"),
    "guard": ("a small guard soldier with a round shield and a spear", "a clean friendly face with two clear dark eyes, brows and "
              "small mouth, smooth warm skin, a steel helmet with a brass rim, a deep red tunic with cream trim, brown leather belt "
              "and boots, a red round shield with a brass rim and boss, wooden spear with a steel tip"),
}
SPAN = {"coal": "1.35", "pad_crystal": "1.12", "well": "1.3", "wall_crystal": "1.12"}
ELEV = {"tempest": "25", "guard": "12"}


def main():
    step, key = sys.argv[1], sys.argv[2]
    os.environ["PROP_SPAN"] = SPAN.get(key, "1.12")
    os.environ["PROP_ELEVATION"] = ELEV.get(key, "35")
    if key == "guard":
        os.environ["PROP_AZ0"] = os.environ.get("PROP_AZ0", "-15")
    stem = os.path.join(T, key)
    base, views = stem + "_base.png", stem + "_views.png"
    if step in ("views", "paint"):
        if not os.path.exists(base) or not os.path.exists(stem + "_paint.png"):
            shutil.copy(stem + "_paint.png", base)
        P.blender("views", stem + ".fbx", base, views)
    if step == "paint":
        what, mats = WHAT[key]
        P.codex_paint(P.FRONT.format(what=what, materials=mats, name="{name}"), stem + "_front_painted.png",
                      [views[:-4] + "_front.png", P.STYLE])
        P.codex_paint(P.SHEET.format(what=what, materials=mats, name="{name}"), stem + "_painted.png",
                      [views, stem + "_front_painted.png"])
    if step in ("paint", "project"):
        P.blender("project", stem + ".fbx", base, stem + "_painted.png", stem + "_paint.png", "1.0", stem + "_front_painted.png")
        shutil.copy(views, stem + "_views_before.png")
        P.blender("views", stem + ".fbx", stem + "_paint.png", stem + "_after.png")


main()
