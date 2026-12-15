"""Before/after sheet of the armour backs (2026-12-15): per set, the in-game back close-up with the plain back (the
judge sheets of fit58/fit59) above the repainted back (the given film). Run: python art/tripo/back_sheet.py fit61-phonehq"""
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
G = os.path.join(ROOT, "reviews", "gear_fit")
SETS = ["Brambleguard", "Lanternwood", "Cinderforge", "Hearthwatch", "Moonstone", "Riftkeeper", "Rimewarden", "Suncrest"]
BEFORE = {"Brambleguard": "fit58-phonehq", "Lanternwood": "fit58-phonehq"}   # (the rest were still plain in fit59)


def cell(film, s, row):
    im = Image.open(os.path.join(G, f"{film}_{s}_back.png")).convert("RGB")
    w, h = im.size
    return im.crop((w * 2 // 3, h * row // 5, w, h * (row + 1) // 5))   # (the back close-up column)


after, row = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 0
cells = [(cell(BEFORE.get(s, "fit59-phonehq"), s, row), cell(after, s, row)) for s in SETS]
cw, ch = cells[0][0].size
sheet = Image.new("RGB", (cw * len(SETS), ch * 2 + 44), (30, 30, 34))
d = ImageDraw.Draw(sheet)
for i, (s, (b, a)) in enumerate(zip(SETS, cells)):
    sheet.paste(b, (i * cw, 22))
    sheet.paste(a.resize((cw, ch)), (i * cw, 44 + ch))
    d.text((i * cw + 6, 5), s + "  before", fill=(255, 230, 150))
    d.text((i * cw + 6, 27 + ch), "after", fill=(150, 255, 170))
out = os.path.join(G, "backs_before_after.png")
sheet.save(out)
print("SHEET", out)
