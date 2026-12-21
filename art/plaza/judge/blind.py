"""Blind A/B sheets for Claude's judge (Lemp 2026-12-17: Codex only paints, Claude judges).
For each model: the phone-camera render (art/blender/phone_proxy.py) and two turntable frames (45 degrees and the
back), all at phone size (360 px). A coin flip decides which model is A; the key goes to a file the judge never sees.
  python art/plaza/judge/blind.py <id> <new label> <live label> <out dir> <key file>
"""
import os
import random
import sys

from PIL import Image

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def strip(d, label):
    tt = Image.open(os.path.join(d, f"{label}_turntable16_paint.png")).convert("RGB")
    w = tt.size[0] // 4
    h = (tt.size[1]) // 4
    cells = [tt.crop(((i % 4) * w, (i // 4) * h + 30, (i % 4 + 1) * w, (i // 4 + 1) * h)) for i in (2, 8)]
    ph = Image.open(os.path.join(d, f"{label}_phone360.png")).convert("RGBA")
    bg = Image.new("RGBA", ph.size, (216, 216, 216, 255))
    bg.alpha_composite(ph)
    tiles = [bg.convert("RGB")] + cells
    tiles = [t.resize((360, int(360 * t.size[1] / t.size[0])), Image.LANCZOS) for t in tiles]
    H = max(t.size[1] for t in tiles)
    out = Image.new("RGB", (360 * 3, H), (216, 216, 216))
    for i, t in enumerate(tiles):
        out.paste(t, (360 * i, 0))
    return out


if __name__ == "__main__":
    pid, new, live, out, key = sys.argv[1:6]
    d = os.path.join(HERE, pid)
    flip = random.random() < 0.5
    a, b = (new, live) if flip else (live, new)
    os.makedirs(out, exist_ok=True)
    strip(d, a).save(os.path.join(out, "A.png"))
    strip(d, b).save(os.path.join(out, "B.png"))
    Image.open(os.path.join(d, "hero.png")).convert("RGB").resize((512, 512)).save(os.path.join(out, "painting.png"))
    with open(key, "w") as f:
        f.write(f"A={a} B={b}\n")
    print("sheets in", out)
