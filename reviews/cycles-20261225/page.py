"""The page where Lemp takes the new or keeps the old version, card by card (cards.py), ready to publish.
  python page.py <folder> <old takes> <new takes, newest first> <shiny take> [--html]      (--html: only index.html, the pictures stay)"""
import html
import json
import os
import sys

from PIL import Image

import cards as K
import judge as J

B = J.B
out, OLD, NEW, SHINY = sys.argv[1], *[[os.path.join(J.GAL, t) for t in a.split(",")] for a in sys.argv[2:5]]
os.makedirs(os.path.join(out, "p"), exist_ok=True)
R = json.load(open(os.path.join(K.HERE, "result.json"))) if os.path.exists(os.path.join(K.HERE, "result.json")) else {}
NOTES = json.load(open(os.path.join(K.HERE, "notes.json"), encoding="utf-8"))
W = 1200


def find(folders, name):
    for f in folders:
        B.GAL = f
        # (a take of the uploaded pieces has them under their own names)
        im = B.open_(name.removeprefix("new_") if os.path.exists(os.path.join(f, "uploaded.txt")) else name)
        if im:
            return im


def box(im):
    """where the models are in a picture of four sides"""
    t = B.trim_row(im)
    if t.size == im.size:
        return (0, 0) + im.size
    # (trim_row gives the cut picture, not the place: find it again by its first corner)
    import numpy as np
    from PIL import ImageFilter
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(3))).astype(int)[45:]
    d = np.abs(a - np.median(a, axis=1, keepdims=True)).sum(axis=2) > 70
    ys, xs = np.where(d)
    x0, x1 = np.percentile(xs, [0.05, 99.95])
    y0, y1 = np.percentile(ys, [0.05, 99.95])
    return max(0, int(x0) - 24), max(0, int(y0) + 21), min(im.width, int(x1) + 24), min(im.height, int(y1) + 69)


def both(k):
    """old and new, cut the same way, so that they can be laid over each other"""
    a, b = find(OLD, k + "-sides"), find(NEW, "new_" + k + "-sides")
    if a and not b and os.environ.get("DRAFT"):
        b = a
    if a and not b:                                 # (not in the newest takes: a piece whose picture is missing must be seen)
        raise SystemExit("no new picture of " + k)
    if not a:
        return None
    if k == "tower_bloom_l1":                       # (turned round in the game's code, not in the model: the back view comes first)
        h, w = b.height, b.width // 2
        t = b.copy()
        t.paste(b.crop((w, 0, 2 * w, h)), (0, 0))
        t.paste(b.crop((0, 0, w, h)), (w, 0))
        b = t
    p, q = box(a), box(b)
    u = (min(p[0], q[0]), min(p[1], q[1]), max(p[2], q[2]), max(p[3], q[3]))
    return a.crop(u), b.crop(u)


def grid(ims, cols, w, h, gap=4):
    s = Image.new("RGB", (cols * w + (cols - 1) * gap, -(-len(ims) // cols) * (h + gap) - gap), (24, 26, 34))
    for i, im in enumerate(ims):
        c = Image.new("RGB", (w, h), im.getpixel((3, im.height // 2)))
        im = B.fit(im, w, h)
        c.paste(im, ((w - im.width) // 2, (h - im.height) // 2))
        s.paste(c, (i % cols * (w + gap), i // cols * (h + gap)))
    return s


def shots(c):
    k = c["kind"]
    if k == "icon":
        f = c["keys"][0][5:] + ".png"
        src = [p for p in (os.path.join(K.ROOT, "art", "icons", d, f) for d in ("", "units")) if os.path.exists(p)][0]
        r = []
        for p in (src, os.path.join(K.CYC, "icons", f)):
            im = Image.open(p).convert("RGBA").resize((300, 300), Image.LANCZOS)
            s = Image.new("RGB", (320, 320), (52, 58, 74))
            s.paste(im, (10, 10), im)
            r.append(s)
        return r
    if k == "worn":
        r = []
        for folders in (OLD, NEW):
            f = [x for x in folders if os.path.exists(os.path.join(x, c["title"] + "-wornfront.png"))][0]
            r.append(J.worn(f, c["title"]))
        return r
    if k == "surface":
        r = []
        for folders in (SHINY, OLD):
            ims = [find(folders, "Suncrest-wornfront"), find(folders, "Riftkeeper-wornfront")]
            ims = [im.crop((im.width // 2 - 300, 0, im.width // 2 + 300, im.height)) for im in ims]
            for n in ("tower_bloom_l3", "enemy_goblin_rigged", "tower_ranger_l3_scrapworks", "pet_babydragon"):
                im = find(folders, n + "-sides")
                x = box(im)
                ims.append(im.crop((x[0], x[1], x[0] + (x[2] - x[0]) // 2, x[3])))
            r.append(grid(ims, 2, 597, 430))
        return r
    if k == "stones":                                    # (one front view of six pieces with a stone)
        r = []
        for folders in (OLD, NEW):
            ims = []
            for n in ("staff_suncrest", "staff_rimewarden", "staff_cinderforge", "staff_riftkeeper", "goggles", "crown"):
                im = find(folders, "gear_" + n + "-sides")
                x = box(im)
                w = (x[2] - x[0]) // 4
                h = x[3] - x[1]
                top = "staff" in n
                l = x[0] if top else x[0] + int(w * 0.24)       # (the wide pieces sit right in their quarter)
                ims.append(im.crop((l, x[1], l + int(w * (1.05 if top else 0.88)), x[1] + (int(h * 0.38) if top else h))))
            r.append(grid(ims, 3, 397, 330))
        return r
    pairs = [p for p in (both(x) for x in c["keys"]) if p]
    if k == "weapons":
        return [grid([p[i].crop((0, 0, p[i].width // 2, p[i].height)) for p in pairs], 3, 397, 380) for i in (0, 1)]
    if not pairs and os.environ.get("DRAFT"):
        return [Image.new("RGB", (W, 200))] * 2
    if not pairs:
        raise SystemExit("no old picture for " + c["id"])
    w = max(a.width for a, _ in pairs)
    r = []
    for i in (0, 1):
        rows = [B.fit(p[i], W, 10000) if p[i].width > p[i].height * 1.6 else B.fit(p[i], W, 620) for p in pairs]
        s = Image.new("RGB", (W, sum(x.height for x in rows) + 6 * (len(rows) - 1)), (24, 26, 34))
        y = 0
        for x in rows:
            s.paste(x.getpixel((3, x.height // 2)), (0, y, W, y + x.height))
            s.paste(x, ((W - x.width) // 2, y))
            y += x.height + 6
        r.append(s)
    return r


cs, rest = K.cards()
assert not rest, rest
NUM = {c["id"]: i + 1 for i, c in enumerate(cs)}
if "--html" not in sys.argv:
    for c in cs:
        a, b = [im.convert("RGB") if im.width <= W else im.convert("RGB").resize((W, int(im.height * W / im.width)), Image.LANCZOS) for im in shots(c)]
        assert a.size == b.size, c["id"]
        # (old above, new below in one file: one download for each card, and the artifact stays under 256 files)
        s = Image.new("RGB", (a.width, a.height * 2))
        s.paste(a, (0, 0))
        s.paste(b, (0, a.height))
        s.save(os.path.join(out, "p", "%d.jpg" % NUM[c["id"]]), quality=82, optimize=True)
E = html.escape
mean = lambda l: sum(l) / len(l)  # noqa: E731
nav, body, missing = "", "", []
for n, g in enumerate(K.GROUPS):
    l = [c for c in cs if c["group"] == g]
    if not l:
        continue
    nav += '<a href="#g%d">%s</a>' % (n, E(g))
    inner = ""
    for c in l:
        keys = ["worn " + c["title"]] if c["kind"] == "worn" else c["keys"]
        rs = [R[k] for k in keys if k in R]
        note = NOTES.get(c["id"], "")
        if not note and c["kind"] != "icon":
            missing.append(c["id"])
        w, h = Image.open(os.path.join(out, "p", "%d.jpg" % NUM[c["id"]])).size
        fig = ""
        for v in ("old", "new"):
            grade = '<small>%.1f</small>' % mean([mean(r[v]) for r in rs]) if rs else ""
            fig += ('<label class="v"><input type="radio" name="%s" value="%s"%s><img class="%s" src="p/%d.jpg" style="aspect-ratio:%d/%d" loading="lazy" alt="%s, %s"><span class="cap"><b>%s</b>%s</span></label>'
                    % (c["id"], v, " checked" if v == "new" else "", v, NUM[c["id"]], w, h // 2, E(c["title"]), v, v.capitalize(), grade))
        inner += ('<article class="%s" id="%s"><div class="t"><h3>%s</h3>%s</div><fieldset><legend class="sr">%s</legend>%s</fieldset><button type="button" class="big" data-id="%s">Look closer</button></article>'
                  % (c["kind"], c["id"], E(c["title"]), "<p>%s</p>" % E(note) if note else "", E(c["title"]), fig, c["id"]))
    both_ = "" if len(l) == 1 else '<div class="all"><button type="button" data-all="new">All new</button><button type="button" data-all="old">All old</button></div>'
    body += '<section id="g%d"><header><h2>%s</h2>%s</header>%s<div class="cards">%s</div></section>' % (n, E(g), both_, "<p>%s</p>" % E(NOTES["group " + g]) if "group " + g in NOTES else "", inner)
page = open(os.path.join(K.HERE, "page.html"), encoding="utf-8").read()
page = page.replace("{{nav}}", nav).replace("{{body}}", body).replace("{{count}}", str(len(cs)))
open(os.path.join(out, "index.html"), "w", encoding="utf-8").write(page)
size = sum(os.path.getsize(os.path.join(out, "p", f)) for f in os.listdir(os.path.join(out, "p")))
print(len(cs), "cards,", len(os.listdir(os.path.join(out, "p"))), "pictures, %.1f MB" % (size / 1e6), "| no note:", " ".join(missing))
