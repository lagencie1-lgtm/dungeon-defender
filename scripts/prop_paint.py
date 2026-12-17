"""Hand-painted surface for a map object (the towers' paint pass, docs/tower-pipeline.md step 5, for the map's trees,
bush, furnace, hoist and keep tower; Lemp 2026-11-25: "make the map objects with the same workflow, painterly and
blender"). The painter (Codex image generation, the owner's ChatGPT login) repaints the model's OWN renders, so the
paint lines up when it is projected back (art/blender/prop_project.py):

  python scripts/prop_paint.py <name> views     render the model from four sides (35 degrees up) + its front view
  python scripts/prop_paint.py <name> front     paint the front view in the game's painted style -> the object's
                                                own target painting (style reference: art/ref3d/tower_ranger_l2.png)
  python scripts/prop_paint.py <name> sheet     paint the four-view sheet in the look of that front painting
  python scripts/prop_paint.py <name> project [strength]   throw both back onto the model -> <name>_paint.png
  python scripts/prop_paint.py <name> all       the four steps in a row

<name> is a model in art/models/ or art/models/mapkit/ (tree_oak, mapkit_furnace_magma, ...). The plain bake is kept
as <name>_base.png (a bad painting can always be thrown away); <name>_views.png, _views_front.png, _front_painted.png
and _painted.png sit next to the model. One painting job at a time, in the foreground (Codex fails in the
background)."""
import glob
import json
import os
import shutil
import subprocess
import sys
import time

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLENDER = sorted(__import__("glob").glob(r"C:\Program Files\Blender Foundation\Blender 5.*\blender.exe"))[-1]
STYLE = os.path.join(ROOT, "art", "ref3d", "tower_ranger_l2.png")

WHAT = {
    "tree_oak": ("a stylised fantasy oak tree", "the crown painted as clusters of soft leaf shapes, warm yellow-green where "
                 "the light from the top left falls and cool deep blue-green in the shade underneath; warm brown bark with "
                 "painted ridges; moss and small grass tufts at the foot"),
    "tree_dead": ("a twisted dead tree", "grey-brown bark with painted ridges, cracks and soft highlights on the upper "
                  "sides of the branches; no leaves"),
    "keep_field_bush": ("a small leafy bush", "soft leaf clusters, warm yellow-green light, cool deep green shade, a few "
                        "small red berries"),
    "mapkit_furnace_magma": ("an old basalt furnace with a chimney", "dark basalt blocks with soft painted edges and warm "
                             "reddish light, iron bands, soot round the mouth and the chimney top"),
    "mapkit_hoist_crystal": ("a timber loading hoist of a crystal mine", "warm dark timber with grain and worn edges, an iron "
                             "pulley, a hemp rope, a wooden crate"),
    "mapkit_tower_forest": ("a ruined stone keep tower with an old tree grown through it", "warm pale cut stone with soft "
                            "painted edges and darker gaps, moss on the tops, brown roots with painted ridges climbing down "
                            "the walls, a crown of soft green leaf clusters, warm light from the top left"),
}
# the tower mastery banners (scripts/mastery_art.py): each is painted in the look of its own target picture
_BANNER = ("a small standing war banner: a squared wooden pole with a crossbar, a blue cloth banner hanging from it "
           "by rope loops, a star over a chevron on the cloth", "warm brown wood with painted grain and scratches, "
           "rich royal blue cloth with soft folds and lighter tops of the folds, twisted tan rope, ")
WHAT["mastery_veteran"] = (_BANNER[0], _BANNER[1] + "a cream star and chevron, the blue faded and dusty toward the "
                           "ragged torn foot with scorched brown edges, a grey-blue patch with tan stitches, dull "
                           "dented brass on the cap and the plate, dark iron at the foot")
WHAT["mastery_champion"] = (_BANNER[0], _BANNER[1] + "a polished gold star and chevron, a bright gold trim round the "
                            "cloth, polished gold cap, ball, plate, end caps, tassels and foot, clean and new")
# the summoned units' rarity banners (scripts/unit_banner_art.py): the same banner, silver, a gem emblem, a pennant foot
WHAT["unit_banner_rare"] = (_BANNER[0].replace("a blue cloth banner", "a sky-blue cloth banner").replace(
    "a star over a chevron", "a faceted silver gem"), "warm brown wood with painted grain and scratches, bright clear sky "
    "blue cloth with soft folds and lighter tops of the folds, a broad polished silver trim round the cloth and its "
    "pointed foot, twisted tan rope, a big faceted white-silver diamond gem with light upper-left facets and cool "
    "grey-blue lower-right facets, polished silver cap, ball, plate, end caps, tassels and foot with cool highlights")
WHAT["unit_banner_epic"] = (_BANNER[0].replace("a blue cloth banner", "a violet cloth banner").replace(
    "a star over a chevron", "three faceted silver gems"), "warm brown wood with painted grain and scratches, rich deep "
    "violet purple cloth with soft folds and lighter tops of the folds, a broad polished silver trim round the cloth "
    "and its pointed foot, twisted tan rope, one big faceted white-silver gem between two small ones with pale lilac "
    "facets, polished silver cap, ball, plate, end caps, tassels and foot with cool highlights")
STYLES = {n: os.path.join(ROOT, "art", "ref3d", n + ".png") for n in ("mastery_veteran", "mastery_champion",
                                                                      "unit_banner_rare", "unit_banner_epic")}
for k in ("tree_oak_b", "tree_oak_c"):
    WHAT[k] = WHAT["tree_oak"]

FRONT = """Image 1 is a render of a 3D model of {what} for a hand-painted fantasy tower defense game, on a white ground.
Image 2 is a painting from the same game: copy its painting style exactly (soft painterly strokes, rich warm shading
with light from the top left, clean readable shapes, small painted details, no outlines drawn round the object).
Repaint image 1 as a finished hand-painted picture in that style: {materials}.

Hard rules: keep exactly the outline, size, position and every part of image 1: do not move, turn, resize, add or
remove anything (every leaf cluster, branch, stone and plank stays where it is). Plain pure white background, no
ground, no ground shadow, no text, no border. Square image.

Use your image generation tool with both images as references and save the result as {name} in the current folder.
Reply only with the file path."""

SHEET = """Image 1 is a model sheet: the same 3D model of {what} seen from four sides in a 2 by 2 grid (top left the
three-quarter front view, top right its right side, bottom left its back, bottom right its left side) on a white
ground. Image 2 is the finished painting of this model from the same angle as the top left view.

Repaint image 1 as a finished hand-painted model sheet in exactly the painting style, colours and surface of image 2:
{materials}.

Hard rules: keep the 2 by 2 layout. Every view stays in exactly the same place, at the same size, with exactly the same
outline as in image 1: do not move, turn, resize, add or remove any part. Paint only what each view shows. Plain pure
white background, no ground, no shadows on the ground, no text, no border, no extra objects. Square image.

Use your image generation tool with both images as references and save the result as {name} in the current folder.
Reply only with the file path."""


def model_path(name):
    for folder in ("art/models", "art/models/mapkit"):
        p = os.path.join(ROOT, folder, name + ".fbx")
        if os.path.exists(p):
            return p
    raise SystemExit("no model " + name)


def find_codex():
    found = sorted(glob.glob(os.path.join(os.path.expanduser("~"), ".vscode", "extensions", "openai.chatgpt-*", "bin",
                                          "windows-x86_64", "codex.exe")))
    if not found:
        raise SystemExit("Codex (the ChatGPT VS Code extension) was not found")
    return found[-1]


def codex_paint(prompt, out, images):
    """one painting job; the prompt first, then the pictures (-i takes several files)"""
    cmd = [find_codex(), "exec", "--skip-git-repo-check", "--sandbox", "workspace-write"]
    models = json.load(open(os.path.expanduser("~/.codex/models_cache.json"), encoding="utf-8")).get("models", [])
    slugs = [m["slug"] for m in models if m["slug"].startswith("gpt-") and "reserve" not in m["slug"]]
    # (CLAUDE.md: Codex paints with gpt-6.2-sol at medium effort, set in art/tripo/pipeline.py; CODEX_MODEL overrides)
    model = os.environ.get("CODEX_MODEL") or ("gpt-6.2-sol" if "gpt-6.2-sol" in slugs else
                                              next((m for m in slugs if "terra" in m), slugs[0] if slugs else None))
    if model:
        cmd += ["-m", model, "-c", "model_reasoning_effort=" + os.environ.get("CODEX_EFFORT", "medium")]
    print("painter", model, os.environ.get("CODEX_EFFORT", "medium"), flush=True)
    folder, name = os.path.dirname(out), os.path.basename(out)
    if os.path.exists(out):
        os.remove(out)
    started = time.time()
    pictures = []
    for p in images:
        pictures += ["-i", p]
    try:
        r = subprocess.run(cmd + [prompt.format(name=name)] + pictures, cwd=folder, capture_output=True, text=True,
                           stdin=subprocess.DEVNULL, encoding="utf-8", errors="ignore", timeout=1500)
        tail = ((r.stdout or "") + (r.stderr or ""))[-600:]
    except subprocess.TimeoutExpired:
        tail = "timed out"
    if not os.path.exists(out):
        made = [p for p in glob.glob(os.path.expanduser("~/.codex/generated_images/*/*.png")) if os.path.getmtime(p) > started]
        if made:
            shutil.copy(max(made, key=os.path.getmtime), out)
    if not os.path.exists(out):
        raise SystemExit("the painter returned no picture: " + tail)
    im = Image.open(out).convert("RGB")
    if im.size != (1024, 1024):
        im.resize((1024, 1024), Image.LANCZOS).save(out)
    print("painted %s in %.0f s" % (name, time.time() - started), flush=True)


def blender(*a):
    r = subprocess.run([BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "prop_project.py"), "--", *a],
                       capture_output=True, text=True, encoding="utf-8", errors="ignore")
    lines = [ln for ln in r.stdout.splitlines() if ln.startswith(("SHEET", "PROJECTED")) or "Error" in ln or "Traceback" in ln]
    print("\n".join(lines), flush=True)
    if not any(ln.startswith(("SHEET", "PROJECTED")) for ln in lines):
        raise SystemExit("Blender step failed:\n" + r.stdout[-1500:])


def main():
    name, step = sys.argv[1], sys.argv[2]
    fbx = model_path(name)
    stem = fbx[:-4]
    tex, base = stem + "_paint.png", stem + "_base.png"
    views, painted, front_painted = stem + "_views.png", stem + "_painted.png", stem + "_front_painted.png"
    what, materials = WHAT[name]
    if step in ("views", "all"):
        # a fresh build wrote a fresh plain texture: that is the base (a rebuilt model has new UVs)
        if not os.path.exists(base) or os.path.getmtime(tex) > os.path.getmtime(base):
            shutil.copy(tex, base)
        blender("views", fbx, base, views)
    if step in ("front", "all"):
        codex_paint(FRONT.format(what=what, materials=materials, name="{name}"), front_painted, [views[:-4] + "_front.png", STYLES.get(name, STYLE)])
    if step in ("sheet", "all"):
        codex_paint(SHEET.format(what=what, materials=materials, name="{name}"), painted, [views, front_painted])
    if step in ("project", "all"):
        strength = sys.argv[3] if len(sys.argv) > 3 and step == "project" else "1.0"
        blender("project", fbx, base, painted, tex, strength, front_painted)


if __name__ == "__main__":
    main()
