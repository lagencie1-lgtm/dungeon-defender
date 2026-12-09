"""Labelled comparison sheet: columns painting / live model / Tripo model; first row the painting's own angle (the
match score renders), then front, right, back and left (the Codex views Tripo got, and both models from that side,
art/blender/parts_render.py at the turntable's camera). Also a phone sheet: the two phone-size stand-ins side by side.
Run: python art/tripo/ballista_l3/compare.py"""
import os
import subprocess

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
BLENDER = sorted(__import__("glob").glob(r"C:\Program Files\Blender Foundation\Blender 5.*\blender.exe"))[-1]
MODELS = {"live": os.path.join(HERE, "work", "live", "tower_ballista_l3.fbx"),
          "tripo": os.path.join(HERE, "work", "tripo", "tower_ballista_l3_tripo.fbx")}
# camera azimuth (deg) per side: the models face -Y, so the front camera is at -90 (turntable frame 0); the tower's
# right side is -X (180), its left +X (0)
SIDES = {"front": -90, "right": 180, "back": 90, "left": 0}
S = 420
BG = (226, 226, 226)


def tile(path):
    im = Image.open(path)
    if im.mode == "RGBA":
        bg = Image.new("RGB", im.size, BG)
        bg.paste(im, (0, 0), im)
        im = bg
    im = im.convert("RGB")
    im.thumbnail((S, S))
    out = Image.new("RGB", (S, S), BG)
    out.paste(im, ((S - im.width) // 2, (S - im.height) // 2))
    return out


def main():
    work = os.path.join(HERE, "work")
    rows = [("painting's angle", os.path.join(ROOT, "art", "ref3d", "tower_ballista_l3.png"),
             os.path.join(HERE, "live_score_render.png"), os.path.join(HERE, "tripo_score_render.png"))]
    for side, az in SIDES.items():
        cells = [os.path.join(HERE, f"view_{side}.png")]
        for label, fbx in MODELS.items():
            out = os.path.join(work, f"cmp_{label}_{side}.png")
            subprocess.run([BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "parts_render.py"), "--", fbx, out,
                            str(az), "8", "512", "persp"], capture_output=True)
            cells.append(out)
        rows.append((side, *cells))
    head = 30
    sheet = Image.new("RGB", (110 + 3 * S, head + len(rows) * S), "white")
    d = ImageDraw.Draw(sheet)
    for i, t in enumerate(["painting (row 1) / Codex view given to Tripo", "live model (v77 kit build)", "Tripo model (hd v3.1)"]):
        d.text((110 + i * S + 6, 10), t, fill="black")
    for r, (name, *cells) in enumerate(rows):
        d.text((6, head + r * S + S // 2), name, fill="black")
        for c, path in enumerate(cells):
            sheet.paste(tile(path), (110 + c * S, head + r * S))
    sheet.save(os.path.join(HERE, "compare_sheet.png"))
    # phone: the two stand-ins (run camera, 120 px and 360 px tall)
    ph = [Image.open(os.path.join(HERE, f"{m}_phone{px}.png")).convert("RGB") for px in (120, 360) for m in ("live", "tripo")]
    w = sum(p.width for p in ph) + 50
    h = max(p.height for p in ph) + 30
    sh = Image.new("RGB", (w, h), "white")
    d = ImageDraw.Draw(sh)
    x = 0
    for p, t in zip(ph, ["live 120 px", "Tripo 120 px", "live 360 px", "Tripo 360 px"]):
        sh.paste(p, (x, 30))
        d.text((x + 4, 8), t, fill="black")
        x += p.width + 10
    sh.save(os.path.join(HERE, "phone_compare.png"))
    print("compare_sheet.png phone_compare.png")


if __name__ == "__main__":
    main()
