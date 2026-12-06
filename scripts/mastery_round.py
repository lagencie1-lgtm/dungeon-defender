"""Logs one round of the mastery banners' workflow (the towers' scripts/tower_round.py for art/blender/mastery_banner.py):
renders the model from the picture's angle (the shape loop's camera: cam_az, cam_el, cam_dist in
art/blender/params/mastery_<tier>.json) and from four sides, scores it against art/ref3d/mastery_<tier>.png
(scripts/match_score.py gates) and writes
  reviews/mastery/<tier>/round_XX.png          picture | model | outline diff, the four sides, the numbers
  reviews/mastery/<tier>/round_XX_flicker.gif  picture and model flipping in one frame
  reviews/mastery/<tier>/rounds.md             one line per round: what changed and the numbers
Run: python scripts/mastery_round.py <tier> <round> model.fbx "what changed this round\""""
import json
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLENDER = sorted(__import__("glob").glob(r"C:\Program Files\Blender Foundation\Blender 5.*\blender.exe"))[-1]


def run(cmd, **env):
    return subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="ignore",
                          env=dict(os.environ, **env)).stdout


def main():
    tier, rnd, fbx = sys.argv[1], int(sys.argv[2]), os.path.abspath(sys.argv[3])
    note = sys.argv[4] if len(sys.argv) > 4 else ""
    P = json.load(open(os.path.join(ROOT, "art", "blender", "params", f"mastery_{tier}.json")))
    az, el, dist = P.get("cam_az", -130), P.get("cam_el", 15), P.get("cam_dist", 3.0)
    folder = os.path.join(ROOT, "reviews", "mastery", tier)
    os.makedirs(folder, exist_ok=True)
    picture = os.path.join(ROOT, "art", "ref3d", f"mastery_{tier}.png")
    stem = os.path.join(folder, f"round_{rnd:02d}")
    render = stem + "_render.png"
    run([BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "render_match.py"), "--", fbx, render, str(az), str(el), "512"],
        HTD_DIST=str(dist))
    out = run([sys.executable, os.path.join(ROOT, "scripts", "match_score.py"), picture, render, stem + "_match.png"]).splitlines()
    sides = []
    for k, a in enumerate((az, az + 90, az + 180, az + 270)):
        p = stem + f"_side{k}.png"
        run([BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "parts_render.py"), "--", fbx, p, str(a), "15", "300", "persp", "lit"])
        if os.path.exists(p):
            sides.append(Image.open(p).convert("RGBA"))
            os.remove(p)
    match = Image.open(stem + "_match.png")
    w = max(match.size[0], 300 * len(sides))
    sheet = Image.new("RGB", (w, 84 + match.size[1] + 300), (255, 255, 255))
    sheet.paste(match, (0, 84))
    for k, s in enumerate(sides):
        bg = Image.new("RGB", s.size, (235, 235, 235))
        bg.paste(s, (0, 0), s)
        sheet.paste(bg.resize((300, 300)), (k * 300, 84 + match.size[1]))
    d = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("arial.ttf", 15)
    except OSError:
        font = ImageFont.load_default()
    d.text((8, 4), f"mastery {tier}, round {rnd}: {note}", fill=(20, 20, 20), font=font)
    d.text((8, 22), out[0] if out else "no score", fill=(20, 20, 20), font=font)
    d.text((8, 40), out[1] if len(out) > 1 else "", fill=(60, 60, 60), font=font)
    third = match.size[0] // 3
    for k, label in enumerate(("target picture", "model (same camera)", "outline: green both, red picture only, blue model only")):
        d.text((k * third + 6, 62), label, fill=(20, 20, 20), font=font)
    sheet.save(stem + ".png")
    for p in (render, stem + "_match.png"):
        if os.path.exists(p):
            os.remove(p)
    with open(os.path.join(folder, "rounds.md"), "a", encoding="utf-8") as log:
        log.write(f"- round {rnd}: {note}\n  {out[0] if out else ''}\n  {out[1] if len(out) > 1 else ''}\n")
    print(stem + ".png")
    print("\n".join(out))


if __name__ == "__main__":
    main()
