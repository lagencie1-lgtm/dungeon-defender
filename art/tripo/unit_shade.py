"""The pale pink unit looks a shade darker (Lemp 2026-12-23, "take all your picks"). In the Forest's sun the
Winter Heart, the Ancient Rootwall and the Starfall Ranger's stone came out near-white: their light paint colours clip.
Blind A/B in the game (reviews/picks-20261223, Astra): the darker paint won all 5 pairs, 5.6 -> 8.6 on average. The ember
Ironoak Wall was tried too (x0.74) and lost 7 to 8, so it keeps its own paint. Per pixel: the lighter it is, the more it is darkened (dark lines stay), and pale colours
get a little fuller, so pink stays pink. The model's own paint is kept as game/before_shade_paint.png (not in git; the
committed original is the version before 2026-12-23) and every run grades from it, so runs never stack.
  python art/tripo/unit_shade.py grade            write game/tripo_paint_1024.png
  python art/tripo/unit_shade.py upload           upload them as new Decals, ids into game_ids.json and Art.luau
"""
import json
import os
import re
import shutil
import sys

import numpy as np
from PIL import Image

import game_upload as G
from paint_grade import to_hsv, to_rgb

# value kept at full brightness, saturation times
PALE = (0.70, 1.30)
LOOKS = {}
for level in ("l1", "l2", "l3"):
    LOOKS["WinterHeart/tower_frost_" + level] = PALE
for level in ("l2", "l3"):
    LOOKS["StarfallRanger/tower_ranger_" + level] = PALE
for level in ("l1", "l2", "root", "thorn"):
    LOOKS["AncientRootwall/tower_barricade_" + level] = PALE


def files(look):
    g = os.path.join(G.HERE, "units", *look.split("/"), "game")
    return os.path.join(g, "tripo_paint_1024.png"), os.path.join(g, "before_shade_paint.png")


def name(look):
    unit, tower = look.split("/")
    return tower + "_" + unit.lower()


def grade():
    for look, (keep, fuller) in LOOKS.items():
        paint, src = files(look)
        if not os.path.exists(src):
            shutil.copyfile(paint, src)
        a = np.asarray(Image.open(src).convert("RGB")).astype(np.float32) / 255
        h, s, v = to_hsv(a)
        light = np.clip(v / 0.8, 0, 1)
        v2 = v * (1 - (1 - keep) * light)
        s2 = np.clip(s * (1 + (fuller - 1) * light), 0, 1)
        out = to_rgb(h, s2, v2)
        Image.fromarray((out * 255 + 0.5).clip(0, 255).astype(np.uint8), "RGB").save(paint)
        print("%-40s mean value %.2f -> %.2f, lightest 5%% %.2f -> %.2f" % (look, v.mean(), v2.mean(),
              np.percentile(v, 95), np.percentile(v2, 95)))


def upload():
    G.KEY = open(os.path.join(G.ROOT, "tools", "roblox-api-key.txt")).read().strip()
    G.UNIVERSE = json.load(open(os.path.join(G.ROOT, "scripts", "publish.json")))["universeId"]
    owner = G.api("GET", f"https://apis.roblox.com/cloud/v2/universes/{G.UNIVERSE}").get("user", "").split("/")[-1]
    for look in LOOKS:
        n = name(look)
        rec = json.load(open(G.IDS))[n]
        if rec.get("paint_before_shade"):
            print("already up", n)
            continue
        new = str(G.create("Decal", n + " paint shade", files(look)[0], "image/png", owner, "Heroes Tower Defense paint"))
        old, rec["paint"] = rec["paint"], new
        rec["paint_before_shade"] = old
        G.save(n, rec)
        raw = open(G.ART, encoding="utf-8", newline="").read()
        raw, hits = re.subn(r'(\tpaint_' + n + r'(?:_\w+)? = ")' + old + r'",[^\r\n]*',
                            lambda m: m.group(1) + new + '",   -- (2026-12-23: a shade darker, art/tripo/unit_shade.py) (was ' + old + ")", raw)
        assert hits, n
        open(G.ART, "w", encoding="utf-8", newline="").write(raw)
        print("uploaded", n, old, "->", new, hits, "lines", flush=True)


{"grade": grade, "upload": upload}[sys.argv[1]]()
