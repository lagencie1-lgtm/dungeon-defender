"""Headwear remakes for the gear fit cycles (2026-12-14, Lemp's 10/10 rule; coordinator: remake the weakest headwear,
shaped for the blocky Roblox head, hollow inside, no plume that reads as hair). The first versions were painted for a
person's round head: a plume, crest or scarf made them sit off the boxy Roblox head, crowns sat on hair.
  python art/tripo/headwear_v2.py paint <Set>/<kind> ...   keeps the old piece in <piece>/_v1/, Codex paints hero.png
Then Tripo (MCP tripo2 first) makes tripo.glb from hero.png, and `python art/tripo/sets.py finish <Set>` the game model.
"""
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pipeline as P  # noqa: E402

# (round 1, 2026-12-14: "a rounded cube" gave boxes and pillows, the helms read as chests and two crowns as
# cushions; kept in _v1/hero_v2a_boxy.png. Round 2 keeps each piece's own design and changes only what made it fit badly.)
SHAPE = {
    "helm": """the SAME helmet as picture 1 (same design, visor, trim, gem, colours and motif), changed only so it fits
a chunky toy figure's big, slightly squarish head: the shell a little wider and deeper and a little rounder-boxy
(like a classic great helm, generous rounded corners, NOT a box or a chest), its lower rim level all round at the
jaw line. Remove the plume, crest, feathers, spikes or crystals that stick up or out from the shell (keep any of
that look as low relief or painted motif on the shell instead); nothing hanging below the rim, no scarf, no cape.
Show it empty, upright as if worn by an invisible hero, front three-quarter view.""",
    # coordinator 2026-12-14: the v2 Riftkeeper helm lost its purple crystals and read as a plain dome.
    "helm_crest": """the SAME helmet as picture 1 (same design, visor, trim, gem, colours and motif), changed only so it
fits a chunky toy figure's big, slightly squarish head: the shell a little wider and deeper and a little rounder-boxy
(like a classic great helm, generous rounded corners, NOT a box or a chest), its lower rim level all round at the jaw
line. KEEP its signature crest of big purple crystals, rebuilt as one chunky solid cluster of 3 to 5 thick faceted
crystals growing straight up out of the top centre of the shell (tallest in the middle, about half the shell's
height, all joined to the shell at a broad base, nothing thin, nothing leaning out past the shell's sides). No plume,
no feathers, nothing hanging below the rim, no scarf, no cape. Show it empty, upright as if worn by an invisible hero,
front three-quarter view.""",
    # (preview judge 2026-12-14: the Moonstone v2 crown's oval band dipped at the back, the head showed through it)
    "crown_ring": """the SAME crown as picture 1 (same points, gems, trim, colours and motif, still clearly a proud crown
with tall points at the front), changed only so it can sit on a chunky toy figure's bald, slightly squarish head: the
band ROUND seen from above (a circle, not an oval), one complete unbroken ring the SAME height all the way round,
front, sides and back (no dip, notch, gap or opening anywhere in it, its bottom edge perfectly level), and a small
soft velvet cap in the set's colour filling the inside of the band (it covers the top of the head). Nothing hanging
down, nothing thin. Show it empty, upright as if worn by an invisible hero, front three-quarter view.""",
    # (preview judge 2026-12-14, hoods 6: the head poked through the top, the face opening sat low over the eyes)
    "hood": """the SAME hood as picture 1 (same cloth, trim, clasp, colours and motif), changed only so it fits a
chunky toy figure's big, slightly squarish head: a roomy rounded hood, its inside clearly bigger than the head all
round (generous room at the top and the back), a wide oval face opening at the front showing the WHOLE face from
the brows to the chin, the opening's edge a neat folded rim, the hood's lower edge resting on the shoulders as a
short round collar all round. No long tail, no cape, nothing hanging down the back, no ears or points on top.
Show it empty, upright as if worn by an invisible hero, front three-quarter view.""",
    "crown": """the SAME crown as picture 1 (same points, gems, trim, colours and motif, still clearly a proud crown with
tall points), changed only so it can sit on a chunky toy figure's bald, slightly squarish head: the band a little
wider and level all round, and a small soft velvet cap in the set's colour filling the inside of the band and showing
only a little between the points (it covers the top of the head; the crown's points and band stay the main read).
Nothing hanging down, nothing thin. Show it empty, upright as if worn by an invisible hero, front three-quarter view.""",
}
PAINT = """Pictures 1-2 are the concept paintings of the {set} gear set from our friendly hand-painted fantasy tower
defence game for 9-13 year olds (played on phones): picture 1 is its current {kind}, picture 2 the whole set. Match
their look exactly: soft painterly shading, chunky readable shapes, the same colours, materials and motif.

Use your image generation tool to paint ONE new square concept painting of the {set} {kind}, redesigned as {shape}
It keeps ONE small marked glowing part painted bright clean near-white with a soft glow (a gem on the front), which the
game tints. Rules: an original design, one subject, centred with a margin, three-quarter front view from slightly
above, plain white background, no ground, no shadow, no text, a bold silhouette that reads at phone size.
Save the image as hero.png in the current folder. Reply only with the file path."""


def paint(piece, shape=None):
    s, kind = piece.split("/")
    d = os.path.join(HERE, "sets", s, kind)
    old = os.path.join(d, "_v1")
    if not os.path.exists(old):
        os.makedirs(old)
        for f in os.listdir(d):
            if f != "_v1":
                src = os.path.join(d, f)
                (shutil.copytree if os.path.isdir(src) else shutil.copy2)(src, os.path.join(old, f))
    if shape:  # a later round: keep the current version as _v2a/
        prev = os.path.join(d, "_v2a")
        os.makedirs(prev, exist_ok=True)
        for f in ("hero.png", "tripo.glb", "final_phone360.png", "tripo_phone360.png"):
            if os.path.exists(os.path.join(d, f)):
                shutil.copy2(os.path.join(d, f), os.path.join(prev, f))
    refs = [os.path.join(old, "hero.png"), os.path.join(HERE, "sets", s, "sheet.png")]
    model = P.codex_image(PAINT.format(set=s, kind=kind, shape=SHAPE[shape or kind]), refs, os.path.join(d, "hero.png"), d)
    with open(os.path.join(d, "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- 2026-12-14 v2 painting (blocky-head fit remake, old piece in _v1/) by {model}{' (' + shape + ')' if shape else ''}\n")
    print("painted", piece, model)


if __name__ == "__main__":
    if sys.argv[1] == "paint":
        for p in sys.argv[2:]:
            paint(*p.split(":"))  # Set/kind or Set/kind:shape
