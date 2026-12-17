"""2x2 gear sheets: ONE Codex call paints four views of two pieces (Lemp 2026-12-17, saving Codex tokens: "tell me
... if there are any improvements we can add so it doesnt use up too much tokens"; rules: one 2x2 sheet per call,
short prompt, one style reference, draft judged by Claude before it is built, at most 2 repaints per sheet).
  legs: greave front | greave back  /  cuisse front | cuisse back
  feet: boot front   | boot side    /  amulet front | amulet back
  python art/tripo/gear_sheets.py paint <legs|feet> <Set> [...] [--again]   sets/<Set>/sheet_<kind>.png (+ the 4 views)
  python art/tripo/gear_sheets.py split <legs|feet> <Set> [...]             cut the sheet into sets/<Set>/<piece>/view_*.png
  python art/tripo/gear_sheets.py finish <legs|feet> <Set> [...]            game models of the Tripo builds (sheet_take.sh)
  python art/tripo/gear_sheets.py amulets <SetA> <SetB> [--again]           (2026-12-17, Lemp's card "Repaint amulets with
      Codex": round 1-3 judge 6-8, "the same colour as the chest emblem") TWO sets' amulets on one sheet, in a metal
      that contrasts with each set's armour; sets/_amulets/<A>+<B>.png, split into sets/<Set>/amulet/view_*.png
Every call is logged in reviews/gear_fit/codex_log.md. Judging is Claude's (FIT_JUDGE=claude), never Codex.
"""
import datetime
import os
import shutil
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


# the amulet's metal against its set's armour (round 1-3: "blends into the chest armour")
CONTRAST = {"Suncrest": "bright polished silver", "Cinderforge": "bright polished silver",
            "Brambleguard": "bright polished silver", "Hearthwatch": "bright polished silver",
            "Lanternwood": "bright polished silver", "Rimewarden": "rich polished gold", "Riftkeeper": "rich polished gold",
            "Moonstone": "rich polished gold"}
PAIR_PROMPT = """Picture 1 shows two armour sets from our friendly hand-painted fantasy game for 9-13 year olds (phones):
LEFT the {a} armour, RIGHT the {b} armour. Match their painterly style exactly: soft shading, chunky readable shapes.
Use your image generation tool to paint ONE square sheet split into a 2x2 grid of four equal squares, each on plain
white with a margin, straight orthographic views (no perspective), lit from the top-left, no ground, no shadow, no text,
no labels, no grid lines. Each square holds one chunky pendant (an AMULET worn on the chest) shaped like a TEARDROP or a
small SHIELD pointing down (NOT round: the armour already has a round emblem in the middle of its chest), about as thick
as a coin stack, with a short loop at the top, no chain, the same size in all four squares.
TOP ROW the {a} amulet: left its FRONT, right its BACK. BOTTOM ROW the {b} amulet: left its FRONT, right its BACK.
The amulets must STAND OUT against their own armour, not match it: the {a} one in {ma}, the {b} one in {mb}, each
with a thick raised rim, a dark enamel ring inside it, and ONE big gem in the middle painted bright near-white with a
soft glow, framed by small details of the set's motif ({a}: {motifa}; {b}: {motifb}). The backs are engraved plates in
the same metal, not plain. Low relief only, nothing sticking out. Save it as {name} in the current folder. Reply only
with the path."""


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


def paint_pair(a, b, again=False):
    sa = [x for x in items.SETS if x[0] == a][0]
    sb = [x for x in items.SETS if x[0] == b][0]
    d = os.path.join(HERE, "sets", "_amulets")
    os.makedirs(d, exist_ok=True)
    key = f"{a}+{b}"
    name = f"{key}.png"
    target = os.path.join(d, name)
    n = calls(key, "amulets")
    if os.path.exists(target) and not again:
        print("painted already", key)
        return
    if n >= MAX_CALLS:
        print("NO MORE REPAINTS", key, n, "calls")
        return
    if os.path.exists(target):
        os.replace(target, os.path.join(d, f"{key}_try{n}.png"))
    # (one style reference: the two sets' armour side by side in one picture)
    ia = Image.open(os.path.join(HERE, "sets", a, sa[4], "hero.png")).convert("RGB")
    ib = Image.open(os.path.join(HERE, "sets", b, sb[4], "hero.png")).convert("RGB")
    h = 640
    ia, ib = ia.resize((ia.width * h // ia.height, h)), ib.resize((ib.width * h // ib.height, h))
    ref = Image.new("RGB", (ia.width + ib.width + 20, h), "white")
    ref.paste(ia, (0, 0))
    ref.paste(ib, (ia.width + 20, 0))
    refp = os.path.join(d, f"{key}_ref.png")
    ref.save(refp)
    prompt = PAIR_PROMPT.format(a=a, b=b, ma=CONTRAST[a], mb=CONTRAST[b], motifa=sa[2], motifb=sb[2], name=name)
    model = P.codex_image(prompt, [refp], target, d)
    w, hh = Image.open(target).size
    when = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    log(f"| {when} | {key} | amulets | {n + 1} | {w}x{hh} | {model} {P.EFFORT} | painted |")
    print("painted", key, f"{w}x{hh}", model, flush=True)


def split_pair(a, b):
    im = Image.open(os.path.join(HERE, "sets", "_amulets", f"{a}+{b}.png")).convert("RGB")
    w, h = im.size
    for row, s in enumerate((a, b)):
        pd = os.path.join(HERE, "sets", s, "amulet")
        os.makedirs(os.path.join(pd, "_v2"), exist_ok=True)
        for view in ("front", "back"):   # (the first amulet's views kept with it in _v2; sheet_take.sh ... _v2)
            old = os.path.join(pd, f"view_{view}.png")
            if os.path.exists(old) and not os.path.exists(os.path.join(pd, "_v2", f"view_{view}.png")):
                shutil.copy(old, os.path.join(pd, "_v2", f"view_{view}.png"))
        for col, view in enumerate(("front", "back")):
            im.crop((col * w // 2, row * h // 2, (col + 1) * w // 2, (row + 1) * h // 2)).save(
                os.path.join(pd, f"view_{view}.png"))
        print("split", s, "amulet")


if __name__ == "__main__":
    again = "--again" in sys.argv
    args = [a for a in sys.argv[1:] if a != "--again"]
    if args[0] == "amulets":
        paint_pair(args[1], args[2], again)
        sys.exit(0)
    if args[0] == "split-amulets":
        split_pair(args[1], args[2])
        sys.exit(0)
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
