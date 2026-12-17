"""2x2 gear sheets: ONE Codex call paints four views of two pieces (Lemp 2026-12-17, saving Codex tokens: "tell me
... if there are any improvements we can add so it doesnt use up too much tokens"; rules: one 2x2 sheet per call,
short prompt, one style reference, draft judged by Claude before it is built, at most 2 repaints per sheet).
  legs: greave front | greave back  /  cuisse front | cuisse back
  feet: boot front   | boot side    /  amulet front | amulet back
  python art/tripo/gear_sheets.py paint <legs|feet> <Set> [...] [--again]   sets/<Set>/sheet_<kind>.png (+ the 4 views)
  python art/tripo/gear_sheets.py split <legs|feet> <Set> [...]             cut the sheet into sets/<Set>/<piece>/view_*.png
  python art/tripo/gear_sheets.py finish <legs|feet> <Set> [...]            game models of the Tripo builds (sheet_take.sh)
Every call is logged in reviews/gear_fit/codex_log.md. Judging is Claude's (FIT_JUDGE=claude), never Codex.
"""
import datetime
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import items  # noqa: E402
import pipeline as P  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))
LOG = os.path.join(ROOT, "reviews", "gear_fit", "codex_log.md")
MAX_CALLS = 3  # the first painting plus at most 2 repaints

SHEETS = {
    "legs": {
        "pieces": (("greave", "front", "back"), ("cuisse", "front", "back")),
        "rows": """TOP ROW, the {set} SHIN GUARD for the lower leg: left its FRONT seen straight on, right its BACK seen
straight on (the calf side). A hollow rounded-square sleeve open at both ends, about one and a half times as tall as
wide, the same width from end to end, a low knee cop at the top of the front flush with the sleeve.
BOTTOM ROW, the {set} THIGH GUARD for the upper leg: left its FRONT straight on, right its BACK straight on. A hollow
rounded-square sleeve open at both ends, about as tall as wide, overlapping plates round the thigh.
Both backs are as rich as their fronts: plates, rivets, trim, a strap with a buckle and the motif all the way round.""",
    },
    "feet": {
        "pieces": (("boot", "front", "side"), ("amulet", "front", "back")),
        "rows": """TOP ROW, the {set} BOOT for a chunky blocky toy foot: left seen straight from the FRONT, right seen
straight from the SIDE (toe pointing right). A sturdy squarish boot, a thick sole, a cuff at the top, no leg inside.
BOTTOM ROW, the {set} AMULET worn on the chest: left its FRONT straight on, right its BACK straight on. A chunky round
or shield-shaped pendant about as thick as a coin stack, with a short loop at the top, no chain.
Both are decorated in the set's motif all the way round; the back of the amulet has an engraved plate, not plain.""",
    },
}

PROMPT = """Picture 1 shows the {set} armour from our friendly hand-painted fantasy game for 9-13 year olds (phones).
Match it exactly: soft painterly shading, chunky readable shapes, the same colours, materials and motif ({motif}).
Use your image generation tool to paint ONE square sheet split into a 2x2 grid of four equal squares, each on plain
white with a margin, the same piece the same size in both squares of a row, straight orthographic views (no
perspective, no three-quarter view), lit from the top-left, no ground, no shadow, no text, no labels, no grid lines.
{rows}
Low relief only: nothing sticking out (no spikes, blades, fins, plumes, fur or hanging straps). One small gem painted
bright near-white with a soft glow on each front. Save it as {name} in the current folder. Reply only with the path."""


def log(line):
    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    new = not os.path.exists(LOG)
    with open(LOG, "a", encoding="utf-8") as f:
        if new:
            f.write("# Codex calls for gear sheets\n\nOne line per Codex call (Lemp 2026-12-17: count them). "
                    "Paints only; all judging is Claude.\n\n| when | set | sheet | try | size | model | result |\n"
                    "|---|---|---|---|---|---|---|\n")
        f.write(line + "\n")


def calls(s, kind):
    if not os.path.exists(LOG):
        return 0
    return sum(1 for l in open(LOG, encoding="utf-8") if l.startswith("| ") and f"| {s} | {kind} |" in l)


def paint(kind, s, again=False):
    _, finish, motif, helm, armour = [x for x in items.SETS if x[0] == s][0]
    d = os.path.join(HERE, "sets", s)
    name = f"sheet_{kind}.png"
    target = os.path.join(d, name)
    n = calls(s, kind)
    if os.path.exists(target) and not again:
        print("painted already", s, kind)
        return
    if n >= MAX_CALLS:
        print("NO MORE REPAINTS", s, kind, n, "calls")
        return
    if os.path.exists(target):
        os.replace(target, os.path.join(d, f"sheet_{kind}_try{n}.png"))
    ref = os.path.join(d, armour, "hero.png")
    rows = SHEETS[kind]["rows"].format(set=s)
    model = P.codex_image(PROMPT.format(set=s, motif=motif, rows=rows, name=name), [ref], target, d)
    w, h = Image.open(target).size
    when = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    log(f"| {when} | {s} | {kind} | {n + 1} | {w}x{h} | {model} {P.EFFORT} | painted |")
    print("painted", s, kind, f"{w}x{h}", model, flush=True)


def split(kind, s):
    d = os.path.join(HERE, "sets", s)
    im = Image.open(os.path.join(d, f"sheet_{kind}.png")).convert("RGB")
    w, h = im.size
    for row, (piece, a, b) in enumerate(SHEETS[kind]["pieces"]):
        pd = os.path.join(d, piece)
        os.makedirs(pd, exist_ok=True)
        for col, view in enumerate((a, b)):
            q = im.crop((col * w // 2, row * h // 2, (col + 1) * w // 2, (row + 1) * h // 2))
            q.save(os.path.join(pd, f"view_{view}.png"))
        print("split", s, piece)


if __name__ == "__main__":
    again = "--again" in sys.argv
    args = [a for a in sys.argv[1:] if a != "--again"]
    cmd, kind, sets = args[0], args[1], args[2:]
    for s in sets:
        if cmd == "paint":
            paint(kind, s, again)
        elif cmd == "split":
            split(kind, s)
        elif cmd == "finish":   # the game model of both pieces (legguards.finish: glow, triangle budget, phone render)
            import legguards
            for piece, _, _ in SHEETS[kind]["pieces"]:
                legguards.finish(s, piece)
