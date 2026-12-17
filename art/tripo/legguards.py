"""Leg guards for the 8 faction sets (Lemp 2026-12-15: "do we also have leg plates?"). The arms carry bracers and pads;
the legs were the avatar's own legs. Each set gets two pieces, painted once and worn mirrored on both legs like the
bracers (HeroService: each REPLACES its leg part, which is hidden under it):
  greave  - the shin guard with its knee cop, round LowerLeg
  cuisse  - the thigh guard, round UpperLeg
The fronts and backs are painted as rich as each other (Lemp 2026-12-14 on the arm guards: "the front looks very nice
but the back looks like just a square in the same colour"): the design runs all the way round.
  python art/tripo/legguards.py paint  <Set> [...]   Codex paints sets/<Set>/<greave|cuisse>/hero.png
  python art/tripo/legguards.py finish <Set> [...]   the game model (gear_finish: glow, ~2,800 tris), phone render
Tripo (MCP tripo2 first, else tripo) makes tripo.glb from each hero.png in between.
"""
import os
import subprocess
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import items  # noqa: E402
import pipeline as P  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))
KINDS = ("greave", "cuisse")
WHAT = {
    "greave": """the {set} GREAVE: a shin guard for the LOWER LEG of a chunky toy figure whose lower leg is a thick,
squarish block. It is a hollow sleeve open at both ends (knee end at the top, ankle end at the bottom), its inside
clearly visible at the open top end, a rounded-square tube that wraps the whole lower leg all round, the same thickness
from end to end, about one and a half times as tall as it is wide. A low rounded knee cop at the top front, flush with
the tube (not sticking out). The front shin plate and the calf at the back are both fully decorated: plates, rivets,
trim and the motif go ALL the way round, so the back is as rich as the front (a strap with a buckle down the calf, a
second plate, the same trim).""",
    "cuisse": """the {set} CUISSE: a thigh guard for the UPPER LEG of a chunky toy figure whose thigh is a thick,
squarish block. It is a hollow sleeve open at both ends (hip end at the top, knee end at the bottom), its inside
clearly visible at the open top end, a rounded-square tube that wraps the whole thigh all round, the same thickness
from end to end, about as tall as it is wide. Overlapping plates or panels round the thigh; the front and the back are
both fully decorated: plates, rivets, trim and the motif go ALL the way round, so the back is as rich as the front.""",
}
PAINT = """Pictures 1-3 are concept paintings of the {set} gear set from our friendly hand-painted fantasy tower defence
game for 9-13 year olds (played on phones): picture 1 the whole set, picture 2 its body armour, picture 3 its forearm
bracer. Match their look exactly: soft painterly shading, chunky readable shapes, the same colours, materials and motif.

Use your image generation tool to paint ONE new square concept painting of {what}
On its outside: the set's {finish} and motif ({motif}) as low relief, trim and straps that lie flat. ONE small marked
glowing part painted bright clean near-white with a soft glow (a small gem on the front), which the game tints.
Nothing sticking out: no spikes, blades, fins, plumes, fur tufts or hanging straps, no foot, no boot, no leg inside.
Rules: an original design, one subject, centred with a margin, standing upright, three-quarter view from slightly
above that shows the front and one side, plain white background, no ground, no shadow, no text, a bold silhouette that
reads at phone size. Save the image as hero.png in the current folder. Reply only with the file path."""


def piece_dir(s, kind):
    d = os.path.join(HERE, "sets", s, kind)
    os.makedirs(d, exist_ok=True)
    return d


def paint(s, kind):
    _, finish, motif, helm, armour = [x for x in items.SETS if x[0] == s][0]
    d = piece_dir(s, kind)
    if os.path.exists(os.path.join(d, "hero.png")):
        print("painted already", s, kind)
        return
    refs = [os.path.join(HERE, "sets", s, "sheet.png"), os.path.join(HERE, "sets", s, armour, "hero.png"),
            os.path.join(HERE, "sets", s, "bracer", "hero.png")]
    refs = [r for r in refs if os.path.exists(r)]
    what = WHAT[kind].format(set=s).replace("\n", " ")
    model = P.codex_image(PAINT.format(set=s, what=what, finish=finish, motif=motif), refs, os.path.join(d, "hero.png"), d)
    with open(os.path.join(d, "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- 2026-12-15 {kind} painting by {model} (effort {P.EFFORT})\n")
    print("painted", s, kind, model, flush=True)


def finish(s, kind):
    d = piece_dir(s, kind)
    glb = os.path.join(d, "tripo.glb")
    if not os.path.exists(glb):
        print("no model yet", s, kind)
        return
    P.cmd_judge = lambda *a: None
    if not os.path.exists(os.path.join(d, "tripo_renders.json")):
        P.cmd_post(f"sets/{s}/{kind}", glb, "tripo")
    g = os.path.join(d, "game")
    B = P.BLENDER
    r = subprocess.run([B, "-b", "-P", os.path.join(HERE, "gear_finish.py"), "--", os.path.join(g, "tripo.fbx"),
                        os.path.join(g, "final.fbx"), kind], capture_output=True, text=True, errors="ignore")
    print(s, kind, " | ".join(l for l in r.stdout.splitlines() if l.startswith(("TRIS", "SCALE", "GLOW", "WHITE f", "GEM"))))
    Image.open(os.path.join(g, "tripo_paint.png")).save(os.path.join(g, "final_paint.png"))
    subprocess.run([B, "-b", "-P", os.path.join(ROOT, "art", "blender", "phone_proxy.py"), "--",
                    os.path.join(g, "final.fbx"), os.path.join(d, "final_phone360.png"), "360"], capture_output=True)


if __name__ == "__main__":
    cmd = {"paint": paint, "finish": finish}[sys.argv[1]]
    for s in sys.argv[2:]:
        for kind in KINDS:
            cmd(s, kind)
