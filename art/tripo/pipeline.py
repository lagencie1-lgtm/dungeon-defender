"""The Tripo batch, per model (Lemp 2026-12-06; the steps of art/tripo/ballista_l3, made general):

  python art/tripo/pipeline.py hero  <id>          Codex paints the hero painting from the brief (new models only)
  python art/tripo/pipeline.py concepts <id> <id>...  Codex paints the hero paintings of several new models as ONE grid
                                                   sheet (saves calls), cropped into each <id>/hero.png
  python art/tripo/pipeline.py flat <sheet>        Codex paints a sheet of flat pictures (items.FLAT_SHEETS), cropped
  python art/tripo/pipeline.py views <id> [note]   Codex paints ONE 2x2 sheet front/right/back/left from the painting,
                                                   cropped to view_*.png (square, plain background)
  python art/tripo/pipeline.py live  <id>          builds the live model (art/models/<id>.fbx) where a builder exists
  python art/tripo/pipeline.py post  <id> <glb> <label>
        Tripo's GLB -> kit form (game/<label>.fbx + paint, 1024 texture), phone stand-ins (120/360 px), 16-frame
        turntables painted and grey, compare sheet, and the blind Codex judge 3 times (vs live where there is one,
        else scored alone against the painting). Writes art/tripo/<id>/<label>_result.json and appends RESULTS.md.

The Tripo steps themselves (upload, multiview_to_model, download) run through the tripo MCP in the Claude session.
Settings chosen in step 0 are in art/tripo/README.md."""
import glob
import json
import os
import random
import re
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
from items import ITEMS  # noqa: E402

BLENDER = sorted(glob.glob(r"C:\Program Files\Blender Foundation\Blender 5.*\blender.exe"))[-1]
# Codex for paintings and judges: Sol 6.2 at medium effort (Lemp 2026-12-07: "more than enough, no need to blast
# with astra").
# Graphical checks (every judge that looks at pictures: JUDGE_MODEL) run on Astra 6.3, everything else stays on
# Sol 6.2 (Lemp 2026-12-19: "make the graphical checks with codex astra 6.3, normal other checks with sol 6.2").
# By hand: CODEX_MODEL / CODEX_JUDGE_MODEL / CODEX_EFFORT. If Astra gives no answer, codex_text falls back to
# MODELS and the log names the model that really answered.
MODELS = [os.environ.get("CODEX_MODEL", "gpt-6.2-sol")]
EFFORT = os.environ.get("CODEX_EFFORT", "medium")
JUDGE_MODEL = os.environ.get("CODEX_JUDGE_MODEL", "gpt-6.3-astra")
BG = "#D8D8D8"


def codex_exe():
    found = sorted(glob.glob(os.path.expandvars(r"%USERPROFILE%\.vscode\extensions\openai.chatgpt-*\bin\windows-x86_64\codex.exe")))
    if found:
        return found[-1]
    return shutil.which("codex") or sys.exit("codex.exe not found")


def folder(id):
    d = os.path.join(HERE, id)
    os.makedirs(d, exist_ok=True)
    return d


def log(id, line):
    with open(os.path.join(folder(id), "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- {time.strftime('%Y-%m-%d %H:%M')} {line}\n")
    print(line)


def codex_image(prompt, images, target, cwd):
    """Codex paints one image into target; returns the model that made it. Raises on usage limits."""
    exe = codex_exe()
    tail = ""
    for model in MODELS:
        started = time.time()
        args = [exe, "exec", "-m", model, "-c", f"model_reasoning_effort={EFFORT}", "--skip-git-repo-check", "--sandbox", "workspace-write", "-C", cwd]
        for p in images:
            args += ["-i", os.path.abspath(p)]
        r = subprocess.run(args + ["-"], input=prompt, capture_output=True, text=True, encoding="utf-8",
                           errors="ignore", timeout=1800)
        tail = (r.stderr or "")[-800:] + (r.stdout or "")[-400:]
        if not os.path.exists(target) or os.path.getmtime(target) < started:
            made = [p for p in glob.glob(os.path.expanduser("~/.codex/generated_images/*/*.png")) if os.path.getmtime(p) > started]
            if made:
                shutil.copy(max(made, key=os.path.getmtime), target)
        if os.path.exists(target) and os.path.getmtime(target) >= started:
            return model
        if re.search(r"usage limit|rate limit|quota", tail, re.I):
            raise SystemExit("CODEX LIMIT: " + tail[-300:])
        print(model, "gave nothing:", tail[-300:])
    raise SystemExit("no image: " + tail[-300:])


def codex_text(prompt, images, model):
    exe = codex_exe()
    out = os.path.join(tempfile.gettempdir(), f"tripo_judge_{os.getpid()}_{random.randrange(10**9)}.txt")
    for m in [model] + [x for x in MODELS if x != model]:
        args = [exe, "exec", "-m", m, "-c", f"model_reasoning_effort={EFFORT}", "--skip-git-repo-check", "--sandbox", "read-only", "--ephemeral", "-o", out]
        for p in images:
            args += ["-i", os.path.abspath(p)]
        r = subprocess.run(args + ["-"], input=prompt, capture_output=True, text=True, encoding="utf-8", errors="ignore",
                           timeout=1800)
        if os.path.exists(out) and open(out, encoding="utf-8").read().strip():
            text = open(out, encoding="utf-8").read()
            os.remove(out)
            return m, text
        if re.search(r"usage limit|rate limit|quota", (r.stderr or "") + (r.stdout or ""), re.I):
            raise SystemExit("CODEX LIMIT")
    raise SystemExit("judge gave no answer")


# ---------------------------------------------------------------- hero painting (new models)
HERO = """Pictures 1-{n} are concept paintings from our friendly hand-painted fantasy tower defence game for 9-13 year
olds. Match their look exactly: soft painterly shading, chunky readable shapes, warm saturated colours, light from the
top-left with a gentle rim light, clean stylised forms (not photo-real, not glossy plastic, no thin fiddly parts).

Use your image generation tool to paint ONE new square concept painting in that same style of: {what}.
Design: {brief}
Rules: an original design (not a copy of any existing game's character); one subject, centred, whole body in frame with
a margin, three-quarter front view from slightly above, plain white background, no ground, no shadow, no text, no
props or effects floating away from the body, a bold silhouette that reads at phone size.
Save the image as hero.png in the current folder. Reply only with the file path."""


def cmd_hero(id):
    it = ITEMS[id]
    d = folder(id)
    refs = it.get("style_refs", [])
    model = codex_image(HERO.format(n=len(refs), what=it["what"], brief=it["brief"]), refs, os.path.join(d, "hero.png"), d)
    log(id, f"hero painting by {model}")


# ---------------------------------------------------------------- several concept paintings in one call
# (Lemp 2026-12-17: save Codex tokens. Every call costs about 18k tokens of overhead, so the concepts of a batch are
# painted as one grid sheet and cropped into each model's hero.png; only concepts that pass Claude's check go on to
# their own views sheet.)
CONCEPTS = """Pictures 1-{n} are concept paintings from our friendly hand-painted fantasy tower defence game for 9-13 year
olds. Match their look exactly: soft painterly shading, chunky readable shapes, warm saturated colours, light from the
top-left with a gentle rim light, clean stylised forms (not photo-real, not glossy plastic, no thin fiddly parts).

Use your image generation tool to paint ONE image: a grid of {cols} columns and {rows} rows of equal square panels, no
borders, no gaps, plain white background in every panel. Each panel is ONE new original concept painting in that style
(not a copy of any existing game's character), centred, whole body in frame with a margin, three-quarter front view
from slightly above, no ground, no shadow, no text or labels, a bold silhouette that reads at phone size.
Panels, left to right, top to bottom:
{panels}
Save the image as concepts_sheet.png in the current folder. Reply only with the file path."""


def grid_of(n):
    cols = min(3, n)
    return cols, (n + cols - 1) // cols


def crop_grid(sheet, n, targets, size=1024):
    im = Image.open(sheet).convert("RGB")
    cols, rows = grid_of(n)
    w, h = im.size
    for i, target in enumerate(targets):
        cx, cy = i % cols, i // cols
        v = im.crop((cx * w // cols, cy * h // rows, (cx + 1) * w // cols, (cy + 1) * h // rows))
        m = max(4, v.size[0] // 100)
        v = v.crop((m, m, v.size[0] - m, v.size[1] - m)).resize((size, size), Image.LANCZOS)
        v.save(target)


def cmd_concepts(ids):
    items = [ITEMS[i] for i in ids]
    refs = items[0].get("style_refs", [])
    cols, rows = grid_of(len(items))
    panels = "\n".join(f"{k + 1}. {it['what']}: {it['brief']}" for k, it in enumerate(items))
    batch = os.path.join(HERE, "_batches", "_".join(i.replace("raid_", "") for i in ids)[:60])
    os.makedirs(batch, exist_ok=True)
    model = codex_image(CONCEPTS.format(n=len(refs), cols=cols, rows=rows, panels=panels), refs,
                        os.path.join(batch, "concepts_sheet.png"), batch)
    crop_grid(os.path.join(batch, "concepts_sheet.png"), len(items), [os.path.join(folder(i), "hero.png") for i in ids])
    for i in ids:
        log(i, f"hero painting by {model} (one concepts sheet with {len(ids)} models: {batch})")


# ---------------------------------------------------------------- flat pictures (2D art) in one call
FLAT = """Pictures 1-{n} are paintings from our friendly hand-painted fantasy tower defence game for 9-13 year olds
(painted wood, parchment and brass UI). Match their look exactly: soft painterly shading, warm saturated colours, chunky
readable shapes, no thin fiddly lines.

Use your image generation tool to paint ONE image: a grid of {cols} columns and {rows} rows of equal square panels, no
borders, no gaps, no text, letters or labels anywhere. Each panel:
{panels}
Save the image as flat_sheet.png in the current folder. Reply only with the file path."""


def cmd_flat(sheet_id):
    from items import FLAT_SHEETS  # noqa: E402
    sheet = FLAT_SHEETS[sheet_id]
    cols, rows = grid_of(len(sheet["panels"]))
    d = os.path.join(HERE, "_flat", sheet_id)
    os.makedirs(d, exist_ok=True)
    panels = "\n".join(f"{k + 1}. {p['brief']}" for k, p in enumerate(sheet["panels"]))
    model = codex_image(FLAT.format(n=len(sheet["refs"]), cols=cols, rows=rows, panels=panels), sheet["refs"],
                        os.path.join(d, "flat_sheet.png"), d)
    crop_grid(os.path.join(d, "flat_sheet.png"), len(sheet["panels"]),
              [os.path.join(d, p["name"] + ".png") for p in sheet["panels"]])
    with open(os.path.join(d, "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- {time.strftime('%Y-%m-%d %H:%M')} flat sheet by {model}\n")
    print("painted", d)


# ---------------------------------------------------------------- four views
VIEWS = """The attached picture is the concept painting of {what} for a friendly hand-painted fantasy tower defence game.

Use your image generation tool to paint ONE square image, a 2x2 grid of four equal square panels, showing this exact
same {noun} from four sides for a 3D modeller: top-left FRONT (straight on), top-right RIGHT side (turned 90 degrees),
bottom-left BACK, bottom-right LEFT side. Rules for every panel:
- the same hand-painted painterly style, colours, materials and details as the painting; it must be the same {noun}
- orthographic-looking, camera level at mid height, no perspective tilt
- the whole {noun} in frame with a margin, same scale and same ground line in all four panels
- plain flat light-grey background ({bg}), no cast shadow, no ground plane, no props, no effects, no text, no labels,
  no panel borders
- chunky, clearly separated parts with visible gaps; no thin lines that would merge
{pose}{extra}
Save the image as views_sheet.png in the current folder. Reply only with the file path."""


def crop_views(d):
    im = Image.open(os.path.join(d, "views_sheet.png")).convert("RGB")
    w, h = im.size
    for name, (cx, cy) in {"front": (0, 0), "right": (1, 0), "back": (0, 1), "left": (1, 1)}.items():
        v = im.crop((cx * w // 2, cy * h // 2, (cx + 1) * w // 2, (cy + 1) * h // 2))
        # (a few pixels in from the panel edge: the painter sometimes leaves a seam line)
        m = max(4, v.size[0] // 100)
        v = v.crop((m, m, v.size[0] - m, v.size[1] - m)).resize((1024, 1024), Image.LANCZOS)
        v.save(os.path.join(d, f"view_{name}.png"))


def cmd_views(id, note=""):
    it = ITEMS[id]
    d = folder(id)
    noun = {"tower": "tower", "pet": "pet", "monster": "creature", "figure": "character"}.get(it["kind"], "object")
    pose = ""
    if it["kind"] in ("monster", "figure", "pet"):
        pose = ("- keep the pose of the painting but neutral and symmetrical for rigging: limbs slightly away from the "
                "body, wings (if any) spread out flat to the sides, nothing held in front of the body; a weapon or staff the "
                "painting shows in a hand STAYS in that hand in every panel, hanging at the side\n")
    extra = it.get("extra", "") + (f"- {note}\n" if note else "")
    model = codex_image(VIEWS.format(what=it["what"], noun=noun, bg=BG, pose=pose, extra=extra), [it["painting"]],
                        os.path.join(d, "views_sheet.png"), d)
    crop_views(d)
    log(id, f"views sheet by {model}" + (f" (note: {note})" if note else ""))


# ---------------------------------------------------------------- live model
def cmd_live(id):
    it = ITEMS[id]
    if not it.get("live"):
        print("no live builder for", id)
        return None
    # (built in a scratch folder: the builders also write their kit paint next to the fbx, and the committed
    # art/models/<id>_paint*.png are the live painterly textures, which must stay; the fbx alone is copied over)
    fbx = os.path.join(ROOT, "art", "models", id + ".fbx")
    tmp = tempfile.mkdtemp(prefix="live_")
    built = os.path.join(tmp, id + ".fbx")
    args = [a.replace("{fbx}", built) for a in it["live"]]
    r = subprocess.run([BLENDER, "-b", "-P", args[0], "--"] + args[1:], capture_output=True, text=True, errors="ignore")
    if not os.path.exists(built):
        print(r.stdout[-1500:], r.stderr[-800:])
        return None
    shutil.copy(built, fbx)
    return fbx


# ---------------------------------------------------------------- post: convert, render, judge
JUDGE_AB = """You are a harsh, independent art director for stylised fantasy games (hand-painted Roblox games for
9-13 year olds, played on phones). Picture 1 is the concept painting of {what}. Pictures 2 and 3, labelled A and B,
are two 3D models of it rendered at phone size from the game's camera. Look only at the model.
For A and for B score 1-10: phone (reads clearly as the painted subject at phone size), framing (whole subject
visible, good proportions for the camera), shape (shape and proportions true to the painting), colour (colours and
materials true to the painting). Then say which is better overall and its 3 biggest flaws with a concrete fix each.
Answer ONLY with JSON: {{"A":{{"phone":n,"framing":n,"shape":n,"colour":n}},"B":{{...}},"better":"A"|"B","flaws":["..."]}}"""

JUDGE_ONE = """You are a harsh, independent art director for stylised fantasy games (hand-painted Roblox games for
9-13 year olds, played on phones). Picture 1 is the concept painting of {what}. Picture 2 is the 3D model of it
rendered at phone size from the game's camera, picture 3 the same model from 16 sides. Look only at the model.
Score 1-10: phone (reads clearly as the painted subject at phone size), framing (whole subject visible, good
proportions for the camera), shape (shape and proportions true to the painting, from every side), colour (colours
and materials true to the painting). Then list its 3 biggest flaws with a concrete fix each.
Answer ONLY with JSON: {{"M":{{"phone":n,"framing":n,"shape":n,"colour":n}},"flaws":["..."]}}"""

KEYS = ("phone", "framing", "shape", "colour")


def parse_json(text):
    m = re.search(r"\{.*\}", text, re.S)
    return json.loads(m.group(0))


def render(fbx, d, label):
    out = {}
    for px in (120, 360):
        p = os.path.join(d, f"{label}_phone{px}.png")
        subprocess.run([BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "phone_proxy.py"), "--", fbx, p, str(px)],
                       capture_output=True)
        out[px] = p
    work = os.path.join(d, "work")
    os.makedirs(work, exist_ok=True)
    subprocess.run([sys.executable, os.path.join(ROOT, "scripts", "turntable16.py"), fbx, os.path.join(work, label), "both"],
                   capture_output=True)
    for kind in ("paint", "grey"):
        t = os.path.join(work, f"{label}_{kind}_turntable16.png")
        if os.path.exists(t):
            os.replace(t, os.path.join(d, f"{label}_turntable16_{kind}.png"))
    return out


def fit(path, h):
    im = Image.open(path).convert("RGBA")
    back = Image.new("RGBA", im.size, (216, 216, 216, 255))
    im = Image.alpha_composite(back, im).convert("RGB")
    return im.resize((max(1, round(im.size[0] * h / im.size[1])), h), Image.LANCZOS)


def compare_sheet(d, label, painting, panels, out):
    h = 420
    cols = [("painting", fit(painting, h))] + [(n, fit(p, h)) for n, p in panels if p and os.path.exists(p)]
    views = [os.path.join(d, f"view_{v}.png") for v in ("front", "right", "back", "left")]
    vrow = [fit(v, 200) for v in views if os.path.exists(v)]
    W = max(sum(c[1].size[0] for c in cols), sum(v.size[0] for v in vrow)) + 20
    sheet = Image.new("RGB", (W, h + 30 + (230 if vrow else 0)), "white")
    dr = ImageDraw.Draw(sheet)
    x = 0
    for name, im in cols:
        sheet.paste(im, (x, 24))
        dr.text((x + 6, 4), name, fill="black")
        x += im.size[0]
    x = 0
    for im in vrow:
        sheet.paste(im, (x, h + 30))
        x += im.size[0]
    sheet.save(out)


def flat(path):
    """the phone stand-in is transparent round the model: the judge gets it on the game-like light grey"""
    if not path:
        return path
    out = path.replace(".png", "_flat.png")
    im = Image.open(path).convert("RGBA")
    Image.alpha_composite(Image.new("RGBA", im.size, (216, 216, 216, 255)), im).convert("RGB").save(out)
    return out


def judge(it, painting, tripo_png, live_png, turntable, runs=3):
    tripo_png, live_png = flat(tripo_png), flat(live_png)
    scores = {"tripo": [], "live": []}
    flaws = []
    who = set()
    for i in range(runs):
        if live_png:
            flip = random.random() < 0.5
            a, b = (tripo_png, live_png) if flip else (live_png, tripo_png)
            m, text = codex_text(JUDGE_AB.format(what=it["what"]), [painting, a, b], JUDGE_MODEL)
            j = parse_json(text)
            t, l = (j["A"], j["B"]) if flip else (j["B"], j["A"])
            scores["tripo"].append(t)
            scores["live"].append(l)
            if (j.get("better") == "A") == flip:
                flaws += j.get("flaws", [])
        else:
            m, text = codex_text(JUDGE_ONE.format(what=it["what"]), [painting, tripo_png, turntable], JUDGE_MODEL)
            j = parse_json(text)
            scores["tripo"].append(j["M"])
            flaws += j.get("flaws", [])
        who.add(m)
    mean = {k: {s: round(statistics.mean(float(r[s]) for r in v), 1) for s in KEYS} for k, v in scores.items() if v}
    return mean, flaws, sorted(who)


def cmd_post(id, glb, label):
    it = ITEMS[id]
    d = folder(id)
    game = os.path.join(d, "game")
    os.makedirs(game, exist_ok=True)
    turn = os.environ.get("TRIPO_TURN", "-90")
    r = subprocess.run([BLENDER, "-b", "-P", os.path.join(HERE, "ballista_l3", "glb_to_kit.py"), "--", glb, game, label,
                        str(it["height"]), turn], capture_output=True, text=True, errors="ignore")
    kit = [l for l in r.stdout.splitlines() if l.startswith("KIT")]
    if not kit:
        raise SystemExit("glb_to_kit failed:\n" + r.stdout[-1500:] + r.stderr[-800:])
    fbx = os.path.join(game, label + ".fbx")
    paint = os.path.join(game, label + "_paint.png")
    small = Image.open(paint)
    small.resize((1024, 1024), Image.LANCZOS).save(os.path.join(game, label + "_paint_1024.png"))
    plain = os.path.join(game, label + "_plain.glb")
    if os.path.exists(plain) and os.path.getsize(plain) > 40e6:
        os.remove(plain)
    t = render(fbx, d, label)
    live_fbx = os.path.join(ROOT, "art", "models", id + ".fbx")
    live = None
    if it.get("live"):
        live_fbx = live_fbx if os.path.exists(live_fbx) else cmd_live(id)
        if live_fbx:
            live = render(live_fbx, d, "live")
    sheet = os.path.join(d, f"{label}_compare.png")
    compare_sheet(d, label, it["painting"], [("live", live and live[360]), (label, t[360])], sheet)
    tri = int(re.search(r"tris (\d+)", kit[0]).group(1))
    json.dump(dict(id=id, label=label, tris=tri, kit=kit[0], live=bool(live)),
              open(os.path.join(d, f"{label}_renders.json"), "w"), indent=1)
    log(id, f"renders {label}: {tri} tris")
    # (Lemp 2026-12-15: all blind scoring is done by Claude, Codex only paints; CODEX_JUDGE=1 brings the Codex judge back)
    if os.environ.get("CODEX_JUDGE") == "1":
        cmd_judge(id, label)
    else:
        print(f"renders ready for Claude's blind check: {sheet}, {label}_phone360.png, {label}_turntable16_paint.png")


def cmd_judge(id, label):
    """the blind judge on the renders post made (run again on its own after a Codex usage limit)"""
    it = ITEMS[id]
    d = folder(id)
    r = json.load(open(os.path.join(d, f"{label}_renders.json")))
    live = os.path.join(d, "live_phone360.png") if r["live"] else None
    mean, flaws, who = judge(it, it["painting"], os.path.join(d, f"{label}_phone360.png"), live,
                             os.path.join(d, f"{label}_turntable16_paint.png"))
    tri = r["tris"]
    res = dict(id=id, label=label, tris=tri, scores=mean, judge=who, flaws=flaws[:6], kit=r["kit"],
               keep=(not live) or sum(mean["tripo"].values()) > sum(mean["live"].values()))
    json.dump(res, open(os.path.join(d, f"{label}_result.json"), "w"), indent=1)
    line = (f"| {id} | {label} | {tri} | " + " / ".join(str(mean["tripo"][k]) for k in KEYS) + " | " +
            (" / ".join(str(mean["live"][k]) for k in KEYS) if "live" in mean else "-") + f" | {'yes' if res['keep'] else 'no'} |")
    with open(os.path.join(HERE, "RESULTS.md"), "a", encoding="utf-8") as f:
        f.write(line + "\n")
    log(id, f"post {label}: {tri} tris, judge {who}: {mean}, keep={res['keep']}")
    print(json.dumps(res, indent=1))


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "hero":
        cmd_hero(sys.argv[2])
    elif cmd == "concepts":
        cmd_concepts(sys.argv[2:])
    elif cmd == "flat":
        cmd_flat(sys.argv[2])
    elif cmd == "views":
        cmd_views(sys.argv[2], " ".join(sys.argv[3:]))
    elif cmd == "crop":
        crop_views(folder(sys.argv[2]))
    elif cmd == "live":
        print(cmd_live(sys.argv[2]))
    elif cmd == "post":
        cmd_post(sys.argv[2], sys.argv[3], sys.argv[4])
    elif cmd == "judge":
        cmd_judge(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "tripo")
