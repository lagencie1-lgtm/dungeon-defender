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


def paint(piece):
    s, kind = piece.split("/")
    d = os.path.join(HERE, "sets", s, kind)
    old = os.path.join(d, "_v1")
    if not os.path.exists(old):
        os.makedirs(old)
        for f in os.listdir(d):
            if f != "_v1":
                src = os.path.join(d, f)
                (shutil.copytree if os.path.isdir(src) else shutil.copy2)(src, os.path.join(old, f))
    refs = [os.path.join(old, "hero.png"), os.path.join(HERE, "sets", s, "sheet.png")]
    model = P.codex_image(PAINT.format(set=s, kind=kind, shape=SHAPE[kind]), refs, os.path.join(d, "hero.png"), d)
    with open(os.path.join(d, "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- 2026-12-14 v2 painting (blocky-head fit remake, old piece in _v1/) by {model}\n")
    print("painted", piece, model)


if __name__ == "__main__":
    if sys.argv[1] == "paint":
        for p in sys.argv[2:]:
            paint(p)
