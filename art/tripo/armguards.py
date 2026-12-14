"""Arm guards for the 8 faction sets (Lemp 2026-12-14: "next I add arm and shoulder guards so sets cover more than the
torso"). The set armours already carry their shoulder plates, so each set gets a pair of BRACERS: one forearm guard,
painted once and worn mirrored on both forearms (HeroService, fitted round each avatar's LowerArm like a helm round the
head: its measured hollow inside, art/tripo/helm_centre.py rays).
  python art/tripo/armguards.py paint <Set> ...   Codex paints sets/<Set>/bracer/hero.png from the set's sheet and armour
Then Tripo (MCP tripo2 first) makes tripo.glb from hero.png, and `python art/tripo/armguards.py finish <Set>` the game
model (the same steps as sets.py finish).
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
PAINT = """Pictures 1-2 are concept paintings of the {set} gear set from our friendly hand-painted fantasy tower defence
game for 9-13 year olds (played on phones): picture 1 the whole set, picture 2 its body armour. Match their look
exactly: soft painterly shading, chunky readable shapes, the same colours, materials and motif.

Use your image generation tool to paint ONE new square concept painting of the {set} BRACER: a forearm guard for the
LEFT arm of a chunky toy figure whose forearm is a thick, slightly squarish block. It is a short hollow sleeve, open at
both ends (elbow end and wrist end), its inside clearly visible at the open top end, a rounded-square tube shape that
wraps the whole forearm all round, the same thickness from end to end (only a neat rolled rim at each end), about
one and a half times as long as it is wide. On its outside: the set's {finish} and motif ({motif}) as low relief, trim
and straps that lie flat. ONE small marked glowing part painted bright clean near-white with a soft glow (a small gem
on the outer face), which the game tints. Nothing sticking out: no spikes, blades, fins, plumes, fur tufts or hanging
straps, no hand, no glove, no arm inside.
Rules: an original design, one subject, centred with a margin, standing upright (elbow end up), three-quarter front
view from slightly above, plain white background, no ground, no shadow, no text, a bold silhouette that reads at
phone size. Save the image as hero.png in the current folder. Reply only with the file path."""


def piece_dir(s):
    d = os.path.join(HERE, "sets", s, "bracer")
    os.makedirs(d, exist_ok=True)
    return d


def paint(s):
    _, finish, motif, helm, armour = [x for x in items.SETS if x[0] == s][0]
    d = piece_dir(s)
    refs = [os.path.join(HERE, "sets", s, "sheet.png"), os.path.join(HERE, "sets", s, armour, "hero.png")]
    refs = [r for r in refs if os.path.exists(r)]
    model = P.codex_image(PAINT.format(set=s, finish=finish, motif=motif), refs, os.path.join(d, "hero.png"), d)
    with open(os.path.join(d, "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- 2026-12-14 bracer painting by {model}\n")
    print("painted", s, model, flush=True)


def finish(s):
    d = piece_dir(s)
    glb = os.path.join(d, "tripo.glb")
    if not os.path.exists(glb):
        print("no model yet", s)
        return
    P.cmd_judge = lambda *a: None
    if not os.path.exists(os.path.join(d, "tripo_renders.json")):
        P.cmd_post(f"sets/{s}/bracer", glb, "tripo")
    g = os.path.join(d, "game")
    B = P.BLENDER
    r = subprocess.run([B, "-b", "-P", os.path.join(HERE, "gear_finish.py"), "--", os.path.join(g, "tripo.fbx"),
                        os.path.join(g, "final.fbx"), "bracer"], capture_output=True, text=True, errors="ignore")
    print(s, " | ".join(l for l in r.stdout.splitlines() if l.startswith(("TRIS", "SCALE", "GLOW", "WHITE f", "GEM"))))
    Image.open(os.path.join(g, "tripo_paint.png")).save(os.path.join(g, "final_paint.png"))
    subprocess.run([B, "-b", "-P", os.path.join(ROOT, "art", "blender", "phone_proxy.py"), "--",
                    os.path.join(g, "final.fbx"), os.path.join(d, "final_phone360.png"), "360"], capture_output=True)


if __name__ == "__main__":
    {"paint": paint, "finish": finish}[sys.argv[1]](*sys.argv[2:3]) if len(sys.argv) == 3 else \
        [{"paint": paint, "finish": finish}[sys.argv[1]](s) for s in sys.argv[2:]]
