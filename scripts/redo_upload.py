"""Puts the pieces improved without Tripo (art/redo) into the game as NEW assets: a live id is never overwritten.
  python scripts/redo_upload.py upload     models (art/redo/game), paints and icons; resumable, ids in art/redo/ids.json
  python scripts/redo_upload.py wire       writes the ids into src/shared/Art.luau (the old id stays in the comment)
                                           and into art/tripo/game_ids.json, so game_upload.py wire keeps them
Pieces in reviews/redo-20261224/keep_live.json keep their live look and are skipped."""
import json
import os
import re
import sys
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "art", "tripo"))
import game_upload as G  # noqa: E402

REDO = os.path.join(ROOT, "art", "redo")
IDS = os.path.join(REDO, "ids.json")
WORK = os.path.join(ROOT, "tools", "art-upload", "redo")
KEEP = json.load(open(os.path.join(ROOT, "reviews", "redo-20261224", "keep_live.json"), encoding="utf-8"))
ids = json.load(open(IDS)) if os.path.exists(IDS) else {}


def names():
    models = [f[:-4] for f in sorted(os.listdir(os.path.join(REDO, "game"))) if f.endswith(".fbx") and f[:-4] not in KEEP]
    icons = [f[:-4] for f in sorted(os.listdir(os.path.join(REDO, "icons"))) if "icon " + f[:-4] not in KEEP]
    return models, icons


def save():
    tmp = IDS + ".tmp"
    json.dump(ids, open(tmp, "w"), indent=1, sort_keys=True)
    os.replace(tmp, IDS)


def upload():
    import upload_art
    G.KEY = open(os.path.join(ROOT, "tools", "roblox-api-key.txt")).read().strip()
    owner = upload_art.creator_user_id()
    os.makedirs(WORK, exist_ok=True)
    models, icons = names()

    def one(job):
        kind, n = job
        rec = ids.setdefault(n, {})
        try:
            if kind == "icon" and not rec.get("icon"):
                small = os.path.join(WORK, n + ".png")
                upload_art.shrink(os.path.join(REDO, "icons", n + ".png"), small, 512 if n.startswith("raid_") else 256)
                rec["icon"] = str(upload_art.image_id_for(G.create("Decal", n, small, "image/png", owner, "Heroes Tower Defense icon")))
            if kind == "model" and not rec.get("paint"):
                small = os.path.join(WORK, n + "_paint.png")
                Image.open(os.path.join(REDO, n + "_paint.jpg")).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(small)
                rec["paint"] = str(upload_art.image_id_for(G.create("Decal", n + " paint", small, "image/png", owner, "Heroes Tower Defense paint")))
            if kind == "model" and not rec.get("model"):
                rec["model"] = str(G.create("Model", n, os.path.join(REDO, "game", n + ".fbx"), "model/fbx", owner, "Heroes Tower Defense model"))
            print("ok", n, rec, flush=True)
        except Exception as e:
            print("FAILED", n, e, flush=True)
    jobs = [("model", n) for n in models] + [("icon", n) for n in icons]
    print(len(models), "models", len(icons), "icons")
    with ThreadPoolExecutor(3) as pool:
        for _ in pool.map(one, jobs):
            save()
    save()


def wire():
    path = os.path.join(ROOT, "src", "shared", "Art.luau")
    text = open(path, encoding="utf-8", newline="").read()
    eol = "\r\n" if "\r\n" in text else "\n"
    models, icons = names()
    count = 0

    def put(block, key, value):
        nonlocal text, count
        start = text.index(block + " = {")
        end = text.index("\n}", start)
        part = text[start:end]
        pat = re.compile(r"\n\t" + re.escape(key) + r' = "(\d*)",[^\r\n]*')
        found = pat.findall(part)
        assert found, (block, key)
        if set(found) == {value}:
            return
        part = pat.sub(lambda m: '\n\t%s = "%s",   -- (2026-12-24: made better without Tripo, art/redo) (was %s)' % (key, value, m.group(1)), part)
        text = text[:start] + part + text[end:]
        count += 1

    game = json.load(open(G.IDS))
    for n in models:
        put("Art.Models", n, ids[n]["model"])
        for extra in [""] + ["_" + p for p in ("barrel", "barrel2", "roof", "crystal") if "\tpaint_%s_%s = " % (n, p) in text]:
            put("Art.Textures", "paint_" + n + extra, ids[n]["paint"])
        if n in game:
            game[n] = {**game[n], "model": ids[n]["model"], "paint": ids[n]["paint"]}
    for n in icons:
        put("Art.Icons", n, ids[n]["icon"])
    open(path, "w", encoding="utf-8", newline="").write(text)
    json.dump(game, open(G.IDS, "w"), indent=1)
    print("changed", count, "ids", eol == "\r\n" and "(crlf)" or "")


if __name__ == "__main__":
    sys.path.insert(0, os.path.join(ROOT, "scripts"))
    {"upload": upload, "wire": wire}[sys.argv[1]]()
