"""Old vs new sheet for the 2026-12-13 redo: per piece the painting, the live version and each try at phone size, with
the blind judge's average (rejudge for the live pieces, the post judge for the tries).  python art/plaza/redo_sheet.py"""
import json
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
ROWS = [("plaza_stall", [("live: grey stand-in", os.path.join(ROOT, "reviews", "plaza", "img", "models6-Plaza-stall.jpg"), "standin_rejudge"),
                         ("Dec 11 r2", "mv35r2", None), ("try 1", "mv35r3", None), ("try 2", "mv35r4", None)]),
        ("plaza_lighthouse", [("live mv35", "mv35", "mv35_rejudge"), ("Dec 11 r2", "mv35r2", None), ("try 1", "mv35r3", None),
                              ("try 2", "mv35r4", None)]),
        ("plaza_ship", [("live mv35", "mv35", "mv35_rejudge"), ("try 1", "mv35r3", None), ("try 2", "mv35r4", None)])]
W = 300
font = ImageFont.truetype("arial.ttf", 18) if os.name == "nt" else ImageFont.load_default()


def score(pid, lab, rj):
    if rj:
        return json.load(open(os.path.join(HERE, pid, rj + ".json")))["avg"]
    s = json.load(open(os.path.join(HERE, pid, lab + "_result.json")))["scores"]["tripo"]
    return round(sum(s.values()) / 4, 2)


sheet = Image.new("RGB", (W * 5, (W + 30) * len(ROWS)), "white")
d = ImageDraw.Draw(sheet)
for r, (pid, cells) in enumerate(ROWS):
    y = r * (W + 30)
    cells = [("painting", os.path.join(HERE, pid, "hero.png"), None)] + cells
    for c, (name, lab, rj) in enumerate(cells):
        path = lab if os.path.isabs(str(lab)) else os.path.join(HERE, pid, f"{lab}_phone360.png")
        im = Image.open(path).convert("RGBA")
        bg = Image.new("RGBA", im.size, (235, 235, 235, 255))
        im = Image.alpha_composite(bg, im).convert("RGB")
        im.thumbnail((W, W))
        sheet.paste(im, (c * W + (W - im.width) // 2, y + 30 + (W - im.height) // 2))
        text = f"{pid[6:]}: {name}" if c == 0 else f"{name}  {score(pid, lab, rj)}"
        d.text((c * W + 6, y + 5), text, fill="black", font=font)
out = os.path.join(ROOT, "reviews", "plaza", "redo-2026-12-13-sheet.jpg")
sheet.save(out, quality=88)
print(out)
