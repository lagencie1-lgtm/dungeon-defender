"""Faction gear sets (items.py SETS): one Codex set sheet per faction, cut into its 8 pieces, then game-ready gear.
  python art/tripo/sets.py sheet  <Set>   Codex paints art/tripo/sets/<Set>/sheet.png (all 8 pieces, one look)
  python art/tripo/sets.py cut    <Set>   cuts the sheet into sets/<Set>/<piece>/hero.png (the painting Tripo models)
  python art/tripo/sets.py finish <Set>   for every piece with tripo.glb: kit + renders (pipeline post, no judge),
                                          gear_finish (live length, white glow part), phone render, set_sheet.png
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
NAMES = {"sword_long": "longsword", "sword_great": "two-handed greatsword", "sword_twin": "short curved twin sword",
         "staff": "magic staff", "bow": "recurve bow", "wrench": "giant tinkerer's wrench", "helm": "knight helmet",
         "hood": "cloth ranger hood", "crown": "crown", "chestplate": "chestplate with shoulder pauldrons",
         "tunic": "cloth tunic with a belt", "mail": "chain mail shirt with a belt"}
SHEET = """Pictures 1-{n} are concept paintings of hero gear from our friendly hand-painted fantasy tower defence game
for 9-13 year olds (played on phones). Use your image generation tool to paint ONE new wide set sheet in exactly that
hand-painted style: the {name} gear set, finish "{finish}", motif: {motif}. All eight pieces clearly belong to one
set (same colours, materials and motif) but each keeps its own readable shape; original designs.
Layout (important, the pieces are cut apart afterwards):
- top row, left to right, all standing upright with the handle at the bottom: {weapons}
- bottom row, left to right: {helm}, {armour} (shown on their own, upright as if worn by an invisible hero, front
  three-quarter view)
- pure flat white background, wide white gaps between all pieces, nothing touching or overlapping, no shadows on
  the ground, no text, no labels, no frames
- every piece has ONE marked glowing part painted bright clean near-white with a soft glow (sword: the fuller groove
  down the blade, staff: the orb, bow: the string, wrench: the jaw piece, helmet/hood/crown: a small gem or plume,
  armour: a round emblem on the chest); the game tints that part with the item's rarity colour
Save the image as sheet.png in the current folder. Reply only with the file path."""


def set_dir(name):
    d = os.path.join(HERE, "sets", name)
    os.makedirs(d, exist_ok=True)
    return d


def pieces(name):
    return [k.split("/")[2] for k in items.ITEMS if k.startswith(f"sets/{name}/")]


def cmd_sheet(name):
    s = [x for x in items.SETS if x[0] == name][0]
    _, finish, motif, helm, armour = s
    d = set_dir(name)
    refs = [os.path.join(HERE, f"gear_{k}", "hero.png") for k in ("sword_long", "staff", helm, armour)]
    weapons = ", ".join(NAMES[k] for k in items.SET_PIECES)
    model = P.codex_image(SHEET.format(n=len(refs), name=name, finish=finish, motif=motif, weapons=weapons,
                                       helm=NAMES[helm], armour=NAMES[armour]), refs, os.path.join(d, "sheet.png"), d)
    with open(os.path.join(d, "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- set sheet by {model}\n")
    print("sheet", name, model)


def runs(flags, min_gap):
    """[start, end) runs of True in flags, joining gaps shorter than min_gap"""
    out = []
    for i, v in enumerate(flags):
        if v:
            if out and i - out[-1][1] < min_gap:
                out[-1][1] = i + 1
            else:
                out.append([i, i + 1])
    return out


def cmd_cut(name):
    """each piece is one connected blob of ink (on a 4x smaller mask, so a thin bowstring stays with its bow);
    the 8 biggest blobs: the 6 highest are the weapons (left to right), the other 2 the helm and the armour"""
    import numpy as np
    from collections import deque
    d = set_dir(name)
    im = Image.open(os.path.join(d, "sheet.png")).convert("RGB")
    a = np.asarray(im).astype(int)
    border = np.concatenate([a[:4].reshape(-1, 3), a[-4:].reshape(-1, 3), a[:, :4].reshape(-1, 3), a[:, -4:].reshape(-1, 3)])
    bg = np.median(border.sum(1))
    # (the painted "white" is an off-white paper with a little noise: ink is what differs clearly from it)
    ink = ((bg - a.sum(2)) > 60) | ((a.max(2) - a.min(2)) > 40)
    S = 4
    h, w = ink.shape[0] // S, ink.shape[1] // S
    m = ink[:h * S, :w * S].reshape(h, S, w, S).any(axis=(1, 3))
    lab = np.zeros((h, w), int)
    blobs = []
    for y0 in range(h):
        for x0 in range(w):
            if m[y0, x0] and not lab[y0, x0]:
                n = len(blobs) + 1
                q = deque([(y0, x0)])
                lab[y0, x0] = n
                cells = []
                while q:
                    y, x = q.popleft()
                    cells.append((y, x))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            yy, xx = y + dy, x + dx
                            if 0 <= yy < h and 0 <= xx < w and m[yy, xx] and not lab[yy, xx]:
                                lab[yy, xx] = n
                                q.append((yy, xx))
                blobs.append((n, cells))
    big = sorted(blobs, key=lambda b: -len(b[1]))[:8]
    if len(big) < 8 or len(big[7][1]) < 0.1 * len(big[0][1]):
        raise SystemExit(f"cut {name}: found {len([b for b in blobs if len(b[1]) > 50])} pieces, wanted 8")
    info = []
    for n, cells in big:
        ys = [c[0] for c in cells]
        xs = [c[1] for c in cells]
        info.append(dict(n=n, cy=sum(ys) / len(ys), cx=sum(xs) / len(xs), box=(min(xs), min(ys), max(xs) + 1, max(ys) + 1)))
    info.sort(key=lambda i: i["cy"])
    order = sorted(info[:6], key=lambda i: i["cx"]) + sorted(info[6:], key=lambda i: i["cx"])
    for i, kind in zip(order, pieces(name)):
        keep = np.repeat(np.repeat(lab == i["n"], S, 0), S, 1)
        x0, y0, x1, y1 = (v * S for v in i["box"])
        crop = np.full((y1 - y0, x1 - x0, 3), 255, "uint8")
        src = np.asarray(im)[y0:y1, x0:x1]
        k = keep[y0:y1, x0:x1]
        crop[k] = src[k]
        crop = Image.fromarray(crop)
        side = int(max(crop.size) * 1.12)
        sq = Image.new("RGB", (side, side), "white")
        sq.paste(crop, ((side - crop.size[0]) // 2, (side - crop.size[1]) // 2))
        pd = os.path.join(d, kind)
        os.makedirs(pd, exist_ok=True)
        sq.resize((1024, 1024), Image.LANCZOS).save(os.path.join(pd, "hero.png"))
        print("cut", name, kind, (x0, y0, x1, y1))


def cmd_finish(name):
    d = set_dir(name)
    P.cmd_judge = lambda *a: None   # (one judge per set sheet, not per piece)
    B = P.BLENDER
    shots = []
    for kind in pieces(name):
        id = f"sets/{name}/{kind}"
        pd = os.path.join(d, kind)
        glb = os.path.join(pd, "tripo.glb")
        if not os.path.exists(glb):
            print("no model yet", id)
            continue
        if not os.path.exists(os.path.join(pd, "tripo_renders.json")):
            P.cmd_post(id, glb, "tripo")
        g = os.path.join(pd, "game")
        r = subprocess.run([B, "-b", "-P", os.path.join(HERE, "gear_finish.py"), "--", os.path.join(g, "tripo.fbx"),
                            os.path.join(g, "final.fbx"), kind], capture_output=True, text=True, errors="ignore")
        print(id, " | ".join(l for l in r.stdout.splitlines() if l.startswith(("SCALE", "GLOW", "WHITE f", "GEM"))))
        Image.open(os.path.join(g, "tripo_paint.png")).save(os.path.join(g, "final_paint.png"))
        shot = os.path.join(pd, "final_phone360.png")
        subprocess.run([B, "-b", "-P", os.path.join(ROOT, "art", "blender", "phone_proxy.py"), "--",
                        os.path.join(g, "final.fbx"), shot, "360"], capture_output=True)
        shots.append(shot)
    if shots:
        ims = [Image.open(s).convert("RGBA") for s in shots]
        size = 360
        out = Image.new("RGBA", (size * len(ims), size), (216, 216, 216, 255))
        for i, s in enumerate(ims):
            s = s.resize((size, size), Image.LANCZOS)
            out.alpha_composite(s, (i * size, 0))
        out.convert("RGB").save(os.path.join(d, "set_sheet.png"))
        print("set sheet", os.path.join(d, "set_sheet.png"))


if __name__ == "__main__":
    {"sheet": cmd_sheet, "cut": cmd_cut, "finish": cmd_finish}[sys.argv[1]](sys.argv[2])
