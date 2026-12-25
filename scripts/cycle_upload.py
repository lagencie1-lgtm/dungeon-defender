"""Puts the pieces of the 20 cycles (art/cycles) into the game as NEW assets: a live id is never overwritten, nothing goes live.
  python scripts/cycle_upload.py list               what would go up
  python scripts/cycle_upload.py upload             models, paints and icons; resumable, ids in art/cycles/ids.json
  python scripts/cycle_upload.py wire               writes the ids into src/shared/Art.luau (the old id stays in the comment)
Pieces in reviews/cycles-20261225/keep_live.json keep their live look: they are not uploaded, and wire puts their old ids back.
A mesh and a paint are two entries: a piece may be only one of them (new paint on the live model, new model in the live paint)."""
import hashlib
import json
import os
import re
import sys
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "art", "tripo"))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import game_upload as G  # noqa: E402
import cycle_trials as C  # noqa: E402

CYC = os.path.join(ROOT, "art", "cycles")
IDS = os.path.join(CYC, "ids.json")
WORK = os.path.join(ROOT, "tools", "art-upload", "cycles")
KEEPF = os.path.join(ROOT, "reviews", "cycles-20261225", "keep_live.json")
KEEP = set(json.load(open(KEEPF, encoding="utf-8"))) if os.path.exists(KEEPF) else set()
ids = json.load(open(IDS)) if os.path.exists(IDS) else {}
NOTE = "2026-12-25: the 20 cycles, art/cycles"


def names():
    f = os.listdir(CYC)
    ok = lambda k: k not in KEEP  # noqa: E731
    models = sorted(x[:-4] for x in f if x.endswith(".fbx") and ok(x[:-4]))
    paints = sorted(x[:-10] for x in f if x.endswith("_paint.png") and ok(x[:-10]))
    icons = sorted(x[:-4] for x in os.listdir(os.path.join(CYC, "icons")) if x.endswith(".png") and ok("icon " + x[:-4]))
    return models, paints, icons


def save():
    tmp = IDS + ".tmp"
    json.dump(ids, open(tmp, "w"), indent=1, sort_keys=True)
    os.replace(tmp, IDS)


def stamp(p):
    return hashlib.md5(open(p, "rb").read()).hexdigest()[:10]


def jobs():
    models, paints, icons = names()
    out = [("model", n, os.path.join(CYC, n + ".fbx")) for n in models]
    out += [("paint", n, os.path.join(CYC, n + "_paint.png")) for n in paints]
    out += [("icon", n, os.path.join(CYC, "icons", n + ".png")) for n in icons]
    return [(k, n, p) for k, n, p in out if ids.get(n, {}).get(k + "_of") != stamp(p)]


def upload():
    import upload_art
    G.KEY = open(os.path.join(ROOT, "tools", "roblox-api-key.txt")).read().strip()
    owner = upload_art.creator_user_id()
    os.makedirs(WORK, exist_ok=True)

    def one(job):
        kind, n, p = job
        rec = ids.setdefault(n, {})
        try:
            small = os.path.join(WORK, "%s_%s.png" % (n, kind))
            if kind == "icon":
                upload_art.shrink(p, small, 256)
                new = upload_art.image_id_for(G.create("Decal", n, small, "image/png", owner, "Heroes Tower Defense icon"))
            elif kind == "paint":
                Image.open(p).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(small)
                new = upload_art.image_id_for(G.create("Decal", n + " paint", small, "image/png", owner, "Heroes Tower Defense paint"))
            else:
                new = G.create("Model", n, p, "model/fbx", owner, "Heroes Tower Defense model")
            rec[kind], rec[kind + "_of"] = str(new), stamp(p)
            print("ok", kind, n, new, flush=True)
        except Exception as e:  # noqa: BLE001
            print("FAILED", kind, n, str(e)[:300], flush=True)
    todo = jobs()
    print(len(todo), "to upload", flush=True)
    with ThreadPoolExecutor(3) as pool:
        for i, _ in enumerate(pool.map(one, todo)):
            if i % 5 == 0:
                save()
    save()
    print("left", len(jobs()))


def wire():
    path = os.path.join(ROOT, "src", "shared", "Art.luau")
    text = open(path, encoding="utf-8", newline="").read()
    eol = "\r\n" if "\r\n" in text else "\n"
    models, paints, icons = names()
    count = 0

    def put(block, key, value, like=None):
        """value None: the old id back"""
        nonlocal text, count
        start = text.index(block + " = {")
        end = text.index("\n}", start)
        part = text[start:end]
        pat = re.compile(r"\n\t" + re.escape(key) + r' = "(\d*)",([^\r\n]*)')
        m = pat.search(part)
        if value is None:
            old = m and re.search(r"\(%s\) \(was (\d*)\)" % re.escape(NOTE), m[2])
            if not old:
                return
            line = '\n\t%s = "%s",   -- (kept in the choice of 2026-12-25)' % (key, old[1])
        elif m:
            if m[1] == value:
                return
            was = re.search(r"\(%s\) \(was (\d*)\)" % re.escape(NOTE), m[2])       # (a second upload: the live id stays the "was")
            line = '\n\t%s = "%s",   -- (%s) (was %s)' % (key, value, NOTE, was[1] if was else m[1])
        else:                                                                        # (a new piece: beside the one it goes with)
            assert like, (block, key)
            at = re.search(r"\n\t" + re.escape(like) + r' = "\d*",[^\r\n]*', part)
            assert at, (block, key, like)
            part = part[:at.end()] + eol + '\t%s = "%s",   -- (%s, new)' % (key, value, NOTE) + part[at.end():]
            text = text[:start] + part + text[end:]
            count += 1
            return
        part = pat.sub(lambda _: line, part)
        text = text[:start] + part + text[end:]
        count += 1

    def like(n, pre=""):
        for a, b in C.LIKE.items():
            if n.startswith(a):
                return pre + n.replace(a, b)
        return None

    def skins(n):
        return [""] + ["_" + p for p in ("barrel", "barrel2", "roof", "crystal") if "\tpaint_%s_%s = " % (n, p) in text]
    for n in models:
        put("Art.Models", n, ids[n]["model"], like(n))
    for n in paints:
        for x in skins(n):
            put("Art.Textures", "paint_" + n + x, ids[n]["paint"], like(n, "paint_"))
    for n in models:                                          # (a piece in another one's paint: the left pad wears the right one's, the low boot the tall one's)
        q = re.match(r"art/cycles/(\w+)_paint\.png", C.paint_of(n) or "")
        if q and q[1] != n:
            put("Art.Textures", "paint_" + n, ids[q[1]]["paint"], like(n, "paint_"))
        elif not q and like(n):                               # (a new piece in a live paint)
            put("Art.Textures", "paint_" + n, re.search(r'\n\tpaint_%s = "(\d+)"' % like(n), text)[1], like(n, "paint_"))
    for n in icons:
        put("Art.Icons", n, ids[n]["icon"])
    for n in sorted(KEEP):
        if n.startswith("icon "):
            put("Art.Icons", n[5:], None)
        else:
            put("Art.Models", n, None)
            for x in skins(n):
                put("Art.Textures", "paint_" + n + x, None)
    open(path, "w", encoding="utf-8", newline="").write(text)
    print("changed", count, "ids")


if __name__ == "__main__":
    if sys.argv[1] == "list":
        m, p, i = names()
        print(len(m), "models", len(p), "paints", len(i), "icons;", len(jobs()), "to upload; kept live:", len(KEEP))
    else:
        {"upload": upload, "wire": wire}[sys.argv[1]]()
