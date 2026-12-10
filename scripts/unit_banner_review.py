"""Review of the summoned units' rarity banners (scripts/unit_banner_art.py; models art/models/unit_banner_<tier>.fbx):
  python scripts/unit_banner_review.py views     turntables (16 sides, painted) and the phone view: the banner planted on
                                                 the live Ranger 2 look's Mark spot (TowerService LEVEL_LOOKS, Config
                                                 TowerMastery MarkHeight / MarkYaw) seen from the run camera
  python scripts/unit_banner_review.py judge     Codex (pipeline.py's Sol, medium) scores each banner 3 times, alone,
                                                 against its target painting: per part and whole, 1-10
  python scripts/unit_banner_review.py sheet     reviews/units/banners/sheet.png: target | model at the picture's angle |
                                                 phone view (and its 2x crop) per banner, with the judge's means
Out: reviews/units/banners/<tier>/ and scores.json."""
import glob
import json
import os
import re
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(ROOT, "art", "tripo"))
import pipeline  # noqa: E402

BLENDER = sorted(glob.glob(r"C:\Program Files\Blender Foundation\Blender 5.*\blender.exe"))[-1]
OUT = os.path.join(ROOT, "reviews", "units", "banners")
TIERS = ["rare", "epic"]
# the live Ranger 2 look (Tripo, 2026-12-08); git-ignored, so from this checkout or the main one
LOOK = next(p for p in (os.path.join(ROOT, "art", "tripo", "tower_ranger_l2", "game", "tripo.fbx"),
                        r"C:\Projekte\dungeon-defender\art\tripo\tower_ranger_l2\game\tripo.fbx")
            if os.path.exists(p[:-4] + "_paint.png"))
LOOK_H, MARK, MARK_H, MARK_YAW = 14.11, [-4.47, -0.20, 0.54], 3.4, 35
PARTS = ["pole, spike and foot", "cap and finial", "crossbar, plate, rope loops and tassels", "cloth and pointed foot",
         "gem emblem", "silver trim and fittings"]

JUDGE = """You are a harsh, independent art director for stylised hand-painted fantasy tower defence games for kids.
The asset is a small {tier} rarity banner: it stands on the corner of a defender tower's plinth and tells the player
this defender is a {Tier} unit. Picture 1 is the concept painting. Picture 2 is a turntable of our 3D model (16 views
around it, then a top view). Picture 3 is a phone-size game view: the banner beside a Ranger tower, seen from the
game's camera (look only at the banner: does it read, is its colour clearly {colour}, does it stay out of the tower's way).
Score each part 1-10 for how well the model matches the painting and reads at phone size:
{parts}
Then score the whole banner 1-10. Answer ONLY with JSON like {{"parts": {{"<part>": n, ...}}, "whole": n,
"weakest": "<one sentence: the biggest flaw and its fix>"}}."""
COLOUR = {"rare": "sky blue (Rare)", "epic": "violet (Epic)"}


def fbx(tier):
    return os.path.join(ROOT, "art", "models", f"unit_banner_{tier}.fbx")


def views():
    for tier in TIERS:
        d = os.path.join(OUT, tier)
        os.makedirs(d, exist_ok=True)
        subprocess.run([sys.executable, os.path.join(HERE, "turntable16.py"), fbx(tier), os.path.join(d, "t16"), "paint"],
                       capture_output=True)
        made = os.path.join(d, "t16_paint_turntable16.png")
        if os.path.exists(made):
            os.replace(made, os.path.join(d, "turntable16.png"))
        for f in glob.glob(os.path.join(d, "t16_paint_*.png")):
            os.remove(f)
        for name, banner in (("phone_ranger_l2", fbx(tier)), ("phone_ranger_l2_none", None)):
            if banner is None and tier != TIERS[0]:
                continue
            spec = {"tower": [LOOK, LOOK_H], "banner": [banner, MARK_H, MARK, MARK_YAW, 0.2] if banner else None}
            sp = os.path.join(d, "spec.json")
            json.dump(spec, open(sp, "w"))
            out = os.path.join(d if banner else OUT, name + ".png")
            r = subprocess.run([BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "mastery_phone.py"), "--", out, sp],
                               capture_output=True, text=True, encoding="utf-8", errors="ignore")
            print(out if os.path.exists(out) else r.stdout[-800:])
            os.remove(sp)
        P = json.load(open(os.path.join(ROOT, "art", "blender", "params", f"unit_banner_{tier}.json")))
        subprocess.run([BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "render_match.py"), "--", fbx(tier),
                        os.path.join(d, "model_at_picture_angle.png"), str(P["cam_az"]), str(P["cam_el"]), "512"],
                       capture_output=True, env=dict(os.environ, HTD_DIST=str(P["cam_dist"])))
        print(tier, "views done")


def stat(vals):
    vals = [float(v) for v in vals if isinstance(v, (int, float))]
    if not vals:
        return None
    return [round(sum(vals) / len(vals), 1), round((max(vals) - min(vals)) / 2, 1)]


def judge():
    path = os.path.join(OUT, "scores.json")
    scores = json.load(open(path)) if os.path.exists(path) else {}
    for tier in sys.argv[2:] or TIERS:
        d = os.path.join(OUT, tier)
        imgs = [os.path.join(ROOT, "art", "ref3d", f"unit_banner_{tier}.png"), os.path.join(d, "turntable16.png"),
                os.path.join(d, "phone_ranger_l2.png")]
        runs, model = [], None
        for _ in range(3):
            model, ans = pipeline.codex_text(JUDGE.format(tier=tier, Tier=tier.capitalize(), colour=COLOUR[tier],
                                                          parts="\n".join("- " + p for p in PARTS)), imgs, pipeline.JUDGE_MODEL)
            m = re.search(r"\{.*\}", ans, re.S)
            try:
                runs.append(json.loads(m.group(0)))
            except Exception:  # noqa: BLE001
                print("unreadable answer:", ans[:200])
        scores[tier] = {"model": f"{model} ({pipeline.EFFORT})", "runs": len(runs),
                        "parts": {p: stat([(r.get("parts") or {}).get(p) for r in runs]) for p in PARTS},
                        "whole": stat([r.get("whole") for r in runs]), "weakest": [r.get("weakest") for r in runs]}
        print(tier, json.dumps(scores[tier], indent=1))
        json.dump(scores, open(path, "w"), indent=1)


def sheet():
    scores = json.load(open(os.path.join(OUT, "scores.json"))) if os.path.exists(os.path.join(OUT, "scores.json")) else {}
    try:
        font, small = ImageFont.truetype("arialbd.ttf", 22), ImageFont.truetype("arial.ttf", 16)
    except OSError:
        font = small = ImageFont.load_default()
    C = 400
    rows = []
    for tier in TIERS:
        d = os.path.join(OUT, tier)
        phone = Image.open(os.path.join(d, "phone_ranger_l2.png")).convert("RGB")
        w, h = phone.size
        crop = phone.crop((w * 0.34, h * 0.18, w * 0.66, h * 0.72))
        cells = [Image.open(os.path.join(ROOT, "art", "ref3d", f"unit_banner_{tier}.png")).convert("RGB"),
                 Image.open(os.path.join(d, "model_at_picture_angle.png")).convert("RGBA"), phone, crop]
        rows.append((tier, cells))
    labels = ["target painting", "model, picture's angle", "phone view (run camera, 1280 x 592)", "phone view, middle 2x"]
    widths = [C, C, int(C * 2.16), int(C * 0.32 * 2.16 / 0.54)]
    W = sum(widths) + 10 * (len(widths) + 1)
    im = Image.new("RGB", (W, 50 + len(rows) * (C + 80)), (24, 22, 20))
    dr = ImageDraw.Draw(im)
    x = 10
    for lab, w in zip(labels, widths):
        dr.text((x, 16), lab, fill=(255, 225, 150), font=small)
        x += w + 10
    for i, (tier, cells) in enumerate(rows):
        y = 50 + i * (C + 80)
        x = 10
        for cell, w in zip(cells, widths):
            if cell.mode == "RGBA":
                bg = Image.new("RGB", cell.size, (235, 235, 235))
                bg.paste(cell, (0, 0), cell)
                cell = bg
            cell = cell.resize((w, C))
            im.paste(cell, (x, y))
            x += w + 10
        s = scores.get(tier)
        line = f"unit_banner_{tier}"
        if s:
            line += f"   Codex judge {s['model']}, {s['runs']} runs: whole {s['whole'][0]} ±{s['whole'][1]}   " + \
                    "   ".join(f"{p.split(',')[0]} {v[0]}" for p, v in s["parts"].items() if v)
        dr.text((10, y + C + 8), line, fill=(255, 255, 255), font=small)
        if s and s["weakest"]:
            dr.text((10, y + C + 32), "weakest: " + (s["weakest"][0] or "")[:190], fill=(200, 200, 200), font=small)
    out = os.path.join(OUT, "sheet.png")
    im.save(out)
    print(out)


if __name__ == "__main__":
    {"views": views, "judge": judge, "sheet": sheet}[sys.argv[1]]()
