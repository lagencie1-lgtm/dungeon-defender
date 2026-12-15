"""Repaints the BACK of a set's chest piece (2026-12-14, Lemp on the back views: "the front looks very nice but the back
looks like just a square in the same colour"; Brambleguard's and Lanternwood's backs were plain smeared areas, the
Tripo texture's back). The repaint-and-project workflow of the towers and pets (art/blender/project_paint.py):

  views    renders the chest piece from behind and from the front (art/blender/render_match.py, white ground)
  paint    Codex repaints the back render in the look of the front: straps, seams, plate edges, the set's emblem,
           the silhouette kept exactly (pipeline.codex_image, the project's Codex model)
  project  throws the painting back onto the model from behind and bakes it into the model's own texture layout
           (project_paint.py: faces the back view sees get the painting, the rest keeps its paint)
  check    renders the result from behind and from the front again, next to the old back

Files in sets/<Set>/<kind>/game/back/: model.fbx (= final.fbx), model_paint.png (= tripo_paint_1024.png), back.png,
front.png, back_painted.png, views.json, out_paint.png, after_back.png, after_front.png, sheet.png.
The new paint goes up as a NEW Decal (game_upload.py), the mesh is unchanged.

Run: python art/tripo/chest_back.py <Set> [views|paint|project|check|all] [piece, e.g. hood; default the chest piece]
"""
import json
import os
import shutil
import subprocess
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import pipeline as P  # noqa: E402

BLENDER = r"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe"
KINDS = ("tunic", "chestplate", "mail")
BACK_AZ, EL, SIZE = 90, 10, 1024   # (render_match.py: azimuth -90 is the front, 90 the back)

LOOK = {
    "Brambleguard": "a moss-green woodland ranger tunic with aged brass fittings, oak-leaf motifs and thorny vine trims",
    "Lanternwood": "an amber-gold lantern-keeper tunic with copper fittings, stitched panels and lantern motifs",
    # (back round 1, 2026-12-14: these six scored 6-8, "the broad centre of the back plate is plain beside the front")
    "Cinderforge": "an ember-orange forge-knight chestplate of hammered copper plates with glowing ember cracks and riveted trims",
    "Hearthwatch": "a brick-red and worn-bronze guard's mail coat with a tabard, flame motifs and bronze trims",
    "Moonstone": "a pearl-white and slate-blue chainmail coat with silver plate trims and crescent-moon motifs",
    "Riftkeeper": "an amethyst and pale-iron crystal knight's chestplate with violet crystal inlays and rune trims",
    "Rimewarden": "an ice-blue and silver chainmail coat with frosted silver plates and snowflake motifs",
    "Suncrest": "a sunlit-brass and ivory paladin chestplate with a sunburst emblem and gold trims",
}


PIECE = None   # (a piece other than the chest piece: the 3rd argument, e.g. "hood")


FULL = (
    # (back round 2, 2026-12-14: Brambleguard 7, Hearthwatch 8: "some shoulder pads and arm guards look like smooth blocks
    # from behind"; the pads were cut from the chest model and share its paint, so the pad backs are painted on the
    # whole chest model with its pads (final_full.fbx), starting from the repainted chest paint)
    " The piece includes its two shoulder pads at the top left and right: give their backs real design too (layered "
    "plates or leather lames with trim bands along each edge, rivets or stitching, a small set motif), not smooth blocks."
)


HOOD = {   # (the look of a piece other than the chest piece, by (set, piece))
    # (back round 1: Brambleguard's hood hangs over the upper back as one plain green dome, over the new back paint)
    ("Brambleguard", "hood"): "a moss-green woodland ranger hood with aged brass trims and oak-leaf motifs; from behind it covers "
                    "the head and the upper back, so give its back stitched panel seams, a leaf-shaped point, an oak-leaf "
                    "trim along its edge and a small brass leaf clasp",
    # (back round 2: Hearthwatch's helm back hangs over the upper back as one broad smooth red plate)
    ("Hearthwatch", "helm"): "a brick-red and worn-bronze guard's helm with a crest and flame motifs; from behind its neck guard "
                   "covers the upper back, so give its back overlapping lames with bronze trim bands, rivets along the "
                   "edges, a raised spine ridge running down from the crest and a small flame emblem; the red cloth scarf "
                   "under the helm drapes over the upper back on some avatars (back round 5: 'a broad, mostly plain "
                   "area across the upper back'), so give the scarf a bronze-trimmed hem, deep folds and a stitched "
                   "flame emblem too",
    # (back round 4, 2026-12-15: Brambleguard and Hearthwatch 8, "the backs of the arm guards are mostly plain between
    # their trim bands"; the guards are worn on the lower AND upper arms, so their backs face the camera from behind)
    ("Hearthwatch", "bracer"): "a brick-red and worn-bronze guard's arm guard with bronze trim bands and a flame "
                               "emblem on its front; give its back two riveted bronze straps with small buckles, a raised "
                               "central ridge, overlapping plate edges and a small flame mark, as designed as the front",
    ("Brambleguard", "bracer"): "a moss-green woodland ranger's leather arm guard with brass trims and an oak-leaf "
                                "emblem on its front; give its back crossed leather laces through brass eyelets, stitched "
                                "panel seams, a thorny vine trim and a small oak leaf, as designed as the front",
}


# (a piece whose model faces another way: its back's azimuth; Hearthwatch's helm faces azimuth -45, so 90 painted its side)
BACK_OF = {("Hearthwatch", "helm"): 140}


def back_az(s):
    return BACK_OF.get((s, PIECE), BACK_AZ)


SUB, SRC = "back", "final.fbx"   # (PIECE "full": the chest piece WITH its shoulder pads, final_full.fbx, in back_full/)


def where(s):
    for k in ((PIECE,) if PIECE and PIECE != "full" else KINDS):
        g = os.path.join(HERE, "sets", s, k, "game")
        if os.path.exists(os.path.join(g, "final.fbx")):
            return g, k
    raise SystemExit("no chest piece for " + s)


def blender(*args):
    r = subprocess.run([BLENDER, "-b", "-P", *args], capture_output=True, text=True, encoding="utf-8", errors="ignore")
    if r.returncode != 0 or "Traceback" in (r.stdout + r.stderr):
        raise SystemExit((r.stdout + r.stderr)[-1500:])
    return r.stdout


def render(fbx, out, az):
    blender(os.path.join(ROOT, "art", "blender", "render_match.py"), "--", fbx, out, str(az), str(EL), str(SIZE))


def views(s):
    g, _ = where(s)
    b = os.path.join(g, SUB)
    os.makedirs(b, exist_ok=True)
    if not os.path.exists(os.path.join(b, "model.fbx")):
        shutil.copy(os.path.join(g, SRC), os.path.join(b, "model.fbx"))
        # (the live paint: final_paint.png where the piece has one (the hood), else the Tripo paint the chest uses)
        live = os.path.join(g, "final_paint.png")
        shutil.copy(live if os.path.exists(live) else os.path.join(g, "tripo_paint_1024.png"), os.path.join(b, "model_paint.png"))
    render(os.path.join(b, "model.fbx"), os.path.join(b, "back.png"), back_az(s))
    render(os.path.join(b, "model.fbx"), os.path.join(b, "front.png"), back_az(s) - 180)
    for n in ("back.png", "front.png"):
        white(os.path.join(b, n))
    print("VIEWS", s, b)


def white(path):
    """onto white (render_match renders a clear ground; Codex and project_paint's outline box want white)"""
    im = Image.open(path).convert("RGBA")
    bg = Image.new("RGBA", im.size, (255, 255, 255, 255))
    bg.alpha_composite(im)
    bg.convert("RGB").save(path)


def paint(s):
    g, kind = where(s)
    b = os.path.join(g, SUB)
    prompt = (
        f"Image 1 is the BACK of a game armour piece ({kind}): {HOOD.get((s, PIECE)) if PIECE and PIECE != 'full' else LOOK.get(s, 'the armour in image 2')}, rendered "
        "from straight behind on a white background. Image 2 is the same piece from the FRONT. The back is a plain, "
        "smeared area; repaint image 1 so the back looks as designed and detailed as the front.\n"
        "- Keep the silhouette EXACTLY: the same outline, size and position on the canvas, nothing added outside it, "
        "the white background kept pure white. Same canvas size as image 1.\n"
        "- Paint it in the exact style, palette, lighting and brush work of image 2 (hand-painted stylised game art, "
        "soft painted shading, no photo texture).\n"
        "- Give the back real armour design that matches the front: the same materials and trims, a back panel with "
        "stitched seams, straps or belts crossing the shoulder blades with buckles, plate or panel edges, a small "
        "version of the set's emblem between the shoulders, the belt continuing round the back. Fill the broad middle "
        "of the back too (overlapping plates, a spine ridge or a central panel with its own trim), not only the edges; "
        "as much design as the front shows.\n"
        + (FULL if PIECE == "full" else "") + "\n"
        "- Readable at phone size: a few clear shapes, strong value contrast between panels and trims; no tiny noise.\n"
        "- No text, no logos, no characters, no body showing, no background objects, no shadow on the ground.\n"
        f"Save the result as {os.path.join(b, 'back_painted.png')}."
    )
    model = P.codex_image(prompt, [os.path.join(b, "back.png"), os.path.join(b, "front.png")],
                          os.path.join(b, "back_painted.png"), b)
    with open(os.path.join(HERE, "sets", s, "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- chest back repaint: Codex {model} ({P.EFFORT}) painted back/back_painted.png\n")
    print("PAINTED", s, "model", model)


def project(s):
    g, _ = where(s)
    b = os.path.join(g, SUB)
    # (the painting at the render's size, so the outline boxes line up)
    im = Image.open(os.path.join(b, "back_painted.png")).convert("RGB")
    if im.size != (SIZE, SIZE):
        im.resize((SIZE, SIZE), Image.LANCZOS).save(os.path.join(b, "back_painted.png"))
    json.dump([{"image": "back_painted.png", "azimuth": back_az(s), "elevation": EL}], open(os.path.join(b, "views.json"), "w"))
    out = blender(os.path.join(ROOT, "art", "blender", "project_paint.py"), "--", os.path.join(b, "model.fbx"),
                  os.path.join(b, "model_paint.png"), os.path.join(b, "views.json"), os.path.join(b, "out_paint.png"), "1024")
    print([l for l in out.splitlines() if "PROJECTED" in l or "WROTE" in l.upper()])


def check(s):
    g, _ = where(s)
    b = os.path.join(g, SUB)
    t = os.path.join(b, "after")
    os.makedirs(t, exist_ok=True)
    shutil.copy(os.path.join(b, "model.fbx"), os.path.join(t, "model.fbx"))
    shutil.copy(os.path.join(b, "out_paint.png"), os.path.join(t, "model_paint.png"))
    render(os.path.join(t, "model.fbx"), os.path.join(b, "after_back.png"), back_az(s))
    render(os.path.join(t, "model.fbx"), os.path.join(b, "after_front.png"), back_az(s) - 180)
    for n in ("after_back.png", "after_front.png"):
        white(os.path.join(b, n))
    names = [("front.png", "front (before)"), ("back.png", "back before"), ("back_painted.png", "the painting"),
             ("after_back.png", "back after (on the model)"), ("after_front.png", "front after")]
    T = 380
    sheet = Image.new("RGB", (T * len(names), T + 26), (30, 30, 34))
    d = ImageDraw.Draw(sheet)
    for i, (n, lab) in enumerate(names):
        sheet.paste(Image.open(os.path.join(b, n)).convert("RGB").resize((T, T)), (i * T, 26))
        d.text((i * T + 6, 6), lab, fill=(255, 230, 150))
    sheet.save(os.path.join(b, "sheet.png"))
    print("SHEET", os.path.join(b, "sheet.png"))


if __name__ == "__main__":
    s = sys.argv[1]
    step = sys.argv[2] if len(sys.argv) > 2 else "all"
    PIECE = sys.argv[3] if len(sys.argv) > 3 else None
    if PIECE == "full":
        SUB, SRC = "back_full", "final_full.fbx"
    for name, fn in (("views", views), ("paint", paint), ("project", project), ("check", check)):
        if step in (name, "all"):
            fn(s)
