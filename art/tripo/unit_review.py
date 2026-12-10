"""Review of a summoned unit's own looks (unit_looks.py; models in art/tripo/units/<UnitId>/<look>/):
  python art/tripo/unit_review.py judge <UnitId> [look..]   Codex (pipeline.py's Sol, medium) scores each model 3 times
                                                            alone against its painting (pipeline JUDGE_ONE: phone,
                                                            framing, shape, colour) -> units/<UnitId>/scores.json
  python art/tripo/unit_review.py floor <UnitId>            Ranger looks: the archers' floor and eave on the new model
                                                            at the live spots (archer_floor.py) -> scores.json
  python art/tripo/unit_review.py sheet <UnitId>            reviews/units/<UnitId>.png: per level, the live look and the
                                                            unit's look side by side from the run camera on a phone frame
                                                            (art/blender/mastery_phone.py, 1280 x 592), the painting, the
                                                            judge's means and the floor
Nothing here uploads anything."""
import json
import os
import re
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import pipeline  # noqa: E402
import unit_looks  # noqa: E402

MAIN = r"C:\Projekte\dungeon-defender"   # (the live looks' git-ignored game files, when this checkout lacks them)
HEIGHT = {"tower_ranger_l1": 11.36, "tower_ranger_l2": 14.11, "tower_ranger_l3": 14.12}
ARCHERS = {"tower_ranger_l1": "-0.6,-1.3", "tower_ranger_l2": "-0.6,-1.9", "tower_ranger_l3": "0.5,-1.75;-1.3,-1.45"}
LIVE_FLOOR = {"tower_ranger_l1": 5.3, "tower_ranger_l2": 6.59, "tower_ranger_l3": 7.67}


def looks(unit):
    return unit_looks.LEVELS[unit_looks.BASE[unit]]


def live_kit(look):
    for base in (ROOT, MAIN):
        p = os.path.join(base, "art", "tripo", look, "game", "tripo.fbx")
        if os.path.exists(p[:-4] + "_paint.png"):
            return p
    return None


def scores_path(unit):
    return os.path.join(HERE, "units", unit, "scores.json")


def load(unit):
    p = scores_path(unit)
    return json.load(open(p)) if os.path.exists(p) else {}


def judge(unit, names):
    s = load(unit)
    what = unit_looks.LOOKS[unit].split(";")[-1].strip()
    for look in names or looks(unit):
        d = os.path.join(HERE, "units", unit, look)
        imgs = [os.path.join(d, "view_front.png"), os.path.join(d, "final_phone360.png"),
                os.path.join(d, "final_turntable16_paint.png")]
        if not all(os.path.exists(p) for p in imgs):
            print(look, "not built yet")
            continue
        runs, model = [], None
        for _ in range(3):
            model, text = pipeline.codex_text(pipeline.JUDGE_ONE.format(what="a defender tower in a kids' tower defence "
                                                                                "game, " + what), imgs, pipeline.JUDGE_MODEL)
            try:
                runs.append(pipeline.parse_json(text))
            except Exception:  # noqa: BLE001
                print("unreadable:", text[:200])
        mean = {k: round(sum(r["M"][k] for r in runs) / len(runs), 1) for k in pipeline.KEYS} if runs else {}
        s.setdefault(look, {})["judge"] = {"model": f"{model} ({pipeline.EFFORT})", "runs": len(runs), "mean": mean,
                                           "total": round(sum(mean.values()), 1),
                                           "flaws": [f for r in runs[:1] for f in r.get("flaws", [])]}
        print(unit, look, mean, "total", s[look]["judge"]["total"], flush=True)
        json.dump(s, open(scores_path(unit), "w"), indent=1)


def floor(unit):
    s = load(unit)
    for look in looks(unit):
        kit = os.path.join(HERE, "units", unit, look, "game", "tripo.fbx")
        if look not in ARCHERS or not os.path.exists(kit):
            continue
        r = subprocess.run([pipeline.BLENDER, "-b", "-P", os.path.join(HERE, "archer_floor.py"), "--", kit,
                            str(HEIGHT[look]), ARCHERS[look]], capture_output=True, text=True, errors="ignore")
        lines = [ln for ln in r.stdout.splitlines() if ln.startswith("FLOOR")]
        s.setdefault(look, {})["floor"] = lines
        print(look, "live floor", LIVE_FLOOR[look], *lines, sep="\n  ")
    json.dump(s, open(scores_path(unit), "w"), indent=1)


def phone(kit, height, out):
    spec = out[:-4] + ".json"
    json.dump({"tower": [kit, height], "banner": None}, open(spec, "w"))
    subprocess.run([pipeline.BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "mastery_phone.py"), "--", out, spec],
                   capture_output=True)
    os.remove(spec)
    return out if os.path.exists(out) else None


def sheet(unit):
    s = load(unit)
    try:
        font, small = ImageFont.truetype("arialbd.ttf", 22), ImageFont.truetype("arial.ttf", 16)
    except OSError:
        font = small = ImageFont.load_default()
    work = os.path.join(HERE, "units", unit, "work")
    os.makedirs(work, exist_ok=True)
    rows = []
    for look in looks(unit):
        d = os.path.join(HERE, "units", unit, look)
        kit = os.path.join(d, "game", "tripo.fbx")
        if not os.path.exists(kit):
            continue
        m = re.search(r"HEIGHT ([\d.]+)", open(os.path.join(d, "log.md")).read())
        h = HEIGHT.get(look) or (float(m.group(1)) if m else __import__("skin_game").SPEC[look][0])   # (two-crossbow looks log MUZZLES, no HEIGHT)
        a = phone(live_kit(look), h, os.path.join(work, f"{look}_live_phone.png")) if live_kit(look) else None
        b = phone(kit, h, os.path.join(work, f"{look}_unit_phone.png"))
        rows.append((look, a, b, os.path.join(d, "view_front.png")))
    CH = 300
    PW = int(CH * 1280 / 592 * 0.55)   # the middle 55 % of the phone frame's width
    W = 10 + (PW + 10) * 2 + CH + 10
    im = Image.new("RGB", (W, 60 + len(rows) * (CH + 74)), (24, 22, 20))
    dr = ImageDraw.Draw(im)
    dr.text((10, 10), f"{unit}: live look | {unit} look, same run camera, phone frame (middle) | its painting",
            fill=(255, 225, 150), font=font)
    for i, (look, a, b, paint) in enumerate(rows):
        y = 50 + i * (CH + 74)
        x = 10
        for p in (a, b):
            if p:
                ph = Image.open(p).convert("RGB")
                w, h = ph.size
                ph = ph.crop((int(w * 0.225), 0, int(w * 0.775), h)).resize((PW, CH))
                im.paste(ph, (x, y))
            x += PW + 10
        im.paste(Image.open(paint).convert("RGB").resize((CH, CH)), (x, y))
        info = s.get(look, {})
        j = info.get("judge")
        line = look.replace("tower_", "") + "_" + unit.lower()
        if j:
            line += f"   Codex {j['model']}, {j['runs']} runs: " + "  ".join(f"{k} {v}" for k, v in j["mean"].items()) + \
                    f"   total {j['total']}/40"
        dr.text((10, y + CH + 6), line, fill=(255, 255, 255), font=small)
        fl = info.get("floor")
        if fl:
            dr.text((10, y + CH + 28), "archers: " + " | ".join(re.sub(r" hits.*", "", f)[6:] for f in fl)
                    + f"   (live floor {LIVE_FLOOR.get(look)})", fill=(200, 200, 200), font=small)
        if j and j["flaws"]:
            dr.text((10, y + CH + 48), "flaw: " + j["flaws"][0][:170], fill=(170, 170, 170), font=small)
    out = os.path.join(ROOT, "reviews", "units", f"{unit}.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    im.save(out)
    print(out)


if __name__ == "__main__":
    cmd, unit = sys.argv[1], sys.argv[2]
    {"judge": lambda: judge(unit, sys.argv[3:]), "floor": lambda: floor(unit), "sheet": lambda: sheet(unit)}[cmd]()
