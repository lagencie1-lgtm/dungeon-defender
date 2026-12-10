"""Uploads the map models that won their blind judge (art/tripo_maps/<id>/<label>_result.json, keep=true) to Roblox as
NEW assets (never a new version of a live id) and records the ids in art/tripo_maps/map_ids.json; `wire` writes them
into src/shared/Art.luau as Models "map_<id>" and Textures "paint_map_<id>".
Each entry: one Model (the kit's fbx) and its paint as a Decal (1024, Roblox's largest texture).
Uses the same upload code as art/tripo/game_upload.py (main checkout). Resumable: entries already in map_ids.json are
skipped.
  python art/tripo_maps/upload.py list            what would go up (winners only, best label per piece)
  python art/tripo_maps/upload.py upload [id..]   upload (all winners, or the named ones)
  python art/tripo_maps/upload.py wire            write the ids into Art.luau
"""
import json
import os
import re
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
ART = os.path.join(ROOT, "src", "shared", "Art.luau")
IDS = os.path.join(HERE, "map_ids.json")
WORK = os.path.join(ROOT, "tools", "art-upload", "tripo_maps")
sys.path.insert(0, os.path.join("C:/Projekte/dungeon-defender", "art", "tripo"))
import game_upload as gu  # noqa: E402  (api, create; its KEY and UNIVERSE are set below)


def total(r):
    s = r["scores"]["tripo"]
    return sum(s.values()) / len(s)


# Pieces uploaded below the keep bar on Lemp's typed go (round 12, "upload go" 2026-12-10): id -> (label, game dir,
# fbx/paint stem). They go in the game only if the map's own grade rises. magma_cliff went up too (map_ids.json:
# model 80402609847839, paint 98321220187839) but left Magma's grade at 3 (takes beauty17/17b), so it is not wired.
FORCED = {"forest_outcrop": ("mv35bg", "game_mv35bg", "mv35b")}


def manifest():
    out = []
    for pid, (lab, gdir, stem) in FORCED.items():
        r = json.load(open(os.path.join(HERE, pid, lab + "_result.json")))
        g = os.path.join(HERE, pid, gdir)
        out.append({"name": "map_" + pid, "label": lab, "score": round(total(r), 1), "tris": r.get("tris"),
                    "fbx": os.path.join(g, stem + ".fbx"), "paint": os.path.join(g, stem + "_paint.png")})
    for pid in sorted(os.listdir(HERE)):
        d = os.path.join(HERE, pid)
        if not os.path.isdir(d) or pid in FORCED:
            continue
        best = None
        for f in os.listdir(d):
            if f.endswith("_result.json"):
                r = json.load(open(os.path.join(d, f)))
                lab = f[: -len("_result.json")]
                if r.get("keep") and (best is None or total(r) > total(best[1])):
                    best = (lab, r)
        if not best:
            continue
        lab, r = best
        g = os.path.join(d, "game")
        out.append({"name": "map_" + pid, "label": lab, "score": round(total(r), 1), "tris": r.get("tris"),
                    "fbx": os.path.join(g, lab + ".fbx"), "paint": os.path.join(g, lab + "_paint.png")})
    return out


def upload(names):
    gu.KEY = open(os.path.join(ROOT, "tools", "roblox-api-key.txt")).read().strip()
    gu.UNIVERSE = json.load(open(os.path.join(ROOT, "scripts", "publish.json")))["universeId"]
    owner = gu.api("GET", f"https://apis.roblox.com/cloud/v2/universes/{gu.UNIVERSE}").get("user", "").split("/")[-1]
    os.makedirs(WORK, exist_ok=True)
    for e in manifest():
        n = e["name"]
        if names and n not in names and n[4:] not in names:
            continue
        ids = json.load(open(IDS)) if os.path.exists(IDS) else {}
        rec = ids.get(n, {})
        if rec.get("label") and rec["label"] != e["label"]:
            rec = {}   # a better re-try won since: its own new ids
        rec["label"] = e["label"]
        try:
            if not rec.get("paint"):
                small = os.path.join(WORK, n + "_paint.png")
                Image.open(e["paint"]).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(small)
                rec["paint"] = str(gu.create("Decal", n + " paint", small, "image/png", owner, "Heroes Tower Defense paint"))
                ids[n] = rec
                json.dump(ids, open(IDS, "w"), indent=1)
            if not rec.get("model"):
                rec["model"] = str(gu.create("Model", n, e["fbx"], "model/fbx", owner, "Heroes Tower Defense model"))
                ids[n] = rec
                json.dump(ids, open(IDS, "w"), indent=1)
            print("ok", n, "model", rec["model"], "paint", rec["paint"], flush=True)
        except Exception as ex:
            print("FAILED", n, ex, flush=True)


def wire():
    ids = json.load(open(IDS))
    full = open(ART, encoding="utf-8").read()

    def set_in(block, key, value, note):
        nonlocal full
        start = full.index(block + " = {")
        end = full.index("\n}", start)
        text = full[start:end]
        pat = re.compile(r"\n\t" + re.escape(key) + r' = "(\d*)",[^\n]*')
        line = '\n\t%s = "%s",   -- %s' % (key, value, note)
        if pat.search(text):
            old = pat.search(text).group(1)
            if old == value:
                return
            text = pat.sub(lambda m: '\n\t%s = "%s",   -- %s (was %s)' % (key, value, note, old or "none"), text, count=1)
        else:
            text = text + line
        full = full[:start] + text + full[end:]

    for e in manifest():
        rec = ids.get(e["name"])
        if not rec or not rec.get("model") or not rec.get("paint") or rec.get("label") != e["label"]:
            continue
        set_in("Art.Models", e["name"], rec["model"], "(map beauty 2026-12-08: Tripo, art/tripo_maps/map_ids.json)")
        set_in("Art.Textures", "paint_" + e["name"], rec["paint"], "(map beauty 2026-12-08: its paint)")
    open(ART, "w", encoding="utf-8").write(full)
    print("wired", len(ids))


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "list":
        m = manifest()
        for e in m:
            ok = os.path.exists(e["fbx"]) and os.path.exists(e["paint"])
            print("ok " if ok else "MISSING", e["name"], e["label"], e["score"], e["tris"], "tris")
        print(len(m), "winners,", 2 * len(m), "uploads")
    elif cmd == "upload":
        upload(sys.argv[2:])
    elif cmd == "wire":
        wire()
