"""Paints rebuilt and repainted pieces without Tripo (2026-12-24, after reviews/astra-20261224/trials.py): each piece lives in
tools/redo/<key>.fbx with its plain paint <key>_paint.png; the painter gets its own renders, paints the front view, then the
four-view sheet, and both are thrown back onto the model. Every painting job runs in its own folder, three at a time.
  python scripts/redo_paint.py views [keys...]     the plain renders (look at the shapes first)
  python scripts/redo_paint.py paint [keys...]     paint and project (skips what is painted already; --again redoes it)
  python scripts/redo_paint.py project [keys...]   the paintings thrown on again (no new painting)
  python scripts/redo_paint.py sheet out.png [--after] keys...
What each piece is and how it is painted: reviews/redo-20261224/what.json and reviews/cycles-20261225/what.json {key: [what, materials, {span, elev, az0, strength}]}"""
import concurrent.futures as cf
import json
import os
import shutil
import subprocess
import sys
import time

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import prop_paint as P  # noqa: E402

T = os.path.join(ROOT, "tools", "redo")
WHAT = {}
for folder in ("redo-20261224", "cycles-20261225"):
    WHAT.update(json.load(open(os.path.join(ROOT, "reviews", folder, "what.json"), encoding="utf-8")))
MODEL = os.environ.get("CODEX_MODEL", "gpt-6.2-sol")


def blender(opt, *a):
    env = dict(os.environ, PROP_SPAN=str(opt.get("span", 1.12)), PROP_ELEVATION=str(opt.get("elev", 32)), PROP_AZ0=str(opt.get("az0", 0)), PROP_CLEAN="1")
    r = subprocess.run([P.BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "prop_project.py"), "--", *a],
                       capture_output=True, text=True, encoding="utf-8", errors="ignore", env=env)
    if not any(ln.startswith(("SHEET", "PROJECTED")) for ln in r.stdout.splitlines()):
        raise RuntimeError("Blender: " + r.stdout[-700:] + r.stderr[-300:])


def codex(key, prompt, out, images):
    """one painting in its own folder; only the picture asked for counts (no 'latest picture' guess: jobs run side by side)"""
    folder = os.path.join(T, "jobs", key + "_" + os.path.basename(out)[:-4].split("_")[-2])
    os.makedirs(folder, exist_ok=True)
    pics = []
    for i, p in enumerate(images):
        q = os.path.join(folder, "image%d.png" % (i + 1))
        shutil.copy(p, q)
        pics += ["-i", q]
    target = os.path.join(folder, "painted.png")
    for attempt in range(3):
        if os.path.exists(target):
            os.remove(target)
        t = time.time()
        cmd = [P.find_codex(), "exec", "--skip-git-repo-check", "--sandbox", "workspace-write", "-m", MODEL, "-c", "model_reasoning_effort=medium",
               prompt.format(name="painted.png")] + pics
        try:
            r = subprocess.run(cmd, cwd=folder, capture_output=True, text=True, stdin=subprocess.DEVNULL, encoding="utf-8", errors="ignore", timeout=900)
            tail = (r.stdout or "")[-300:] + (r.stderr or "")[-500:]
        except subprocess.TimeoutExpired:
            tail = "timed out"
        if os.path.exists(target):
            im = Image.open(target).convert("RGB")
            im.resize((1024, 1024), Image.LANCZOS).save(out)
            print("painted %s %s in %.0f s by %s" % (key, os.path.basename(out), time.time() - t, MODEL), flush=True)
            return
        print("RETRY", key, tail.replace("\n", " ")[-400:], flush=True)
        if "usage limit" in tail.lower():
            raise RuntimeError("LIMIT " + tail[-200:])
    raise RuntimeError("no picture")


def views(key):
    what, mats, opt = WHAT[key]
    stem = os.path.join(T, key)
    if not os.path.exists(stem + "_base.png"):
        im = Image.open(stem + "_paint.png").convert("RGB")
        if im.size[0] < 1024:
            im = im.resize((1024, 1024), Image.LANCZOS)
        im.save(stem + "_base.png")
    blender(opt, "views", stem + ".fbx", stem + "_base.png", stem + "_views.png")


def soften(path, dark, cool=0.0):
    """the game's sun burns light paint out to white (blind check round 1): the lights are pressed together, hue kept"""
    a = np.asarray(Image.open(path).convert("RGB")).astype(float) / 255 * dark
    top, low = a.max(2), a.min(2)
    light = a @ np.array([0.3, 0.59, 0.11])
    calm = np.clip((0.85 - (top - low) / np.maximum(top, 0.01)) / 0.25, 0, 1)      # (fire, gems and gold keep their glow)
    want = np.where(light > 0.55, 0.55 + (light - 0.55) * 0.5, light)
    if cool:        # (the forest's sun turns sand-coloured stone orange: only the orange texels lose colour, moss keeps its green)
        orange = np.clip((a[..., 0] - a[..., 1]) * 8, 0, 1) * cool
        a = a * (1 - orange[..., None]) + light[..., None] * np.array([1.03, 1.0, 0.95]) * orange[..., None]
    a *= (1 + (want / np.maximum(light, 0.01) - 1) * calm)[..., None]
    Image.fromarray((a.clip(0, 1) * 255).astype("uint8")).save(path)


def project(key):
    opt = WHAT[key][2]
    stem = os.path.join(T, key)
    blender(opt, "project", stem + ".fbx", stem + "_base.png", stem + "_sheet_painted.png", stem + "_paint.png", str(opt.get("strength", 1.0)), stem + "_front_painted.png")
    soften(stem + "_paint.png", opt.get("dark", 0.86 if key.endswith("_forest") or key in ("keep_ring", "keep_pedestal") else 0.95), 0.4 if key.endswith("_forest") else 0.0)
    blender(opt, "views", stem + ".fbx", stem + "_paint.png", stem + "_after.png")
    print("DONE", key, flush=True)


def paint(key):
    what, mats, opt = WHAT[key]
    stem = os.path.join(T, key)
    try:
        if not os.path.exists(stem + "_views_front.png"):
            views(key)
        if AGAIN or not os.path.exists(stem + "_front_painted.png"):
            codex(key, P.FRONT.format(what=what, materials=mats, name="{name}"), stem + "_front_painted.png", [stem + "_views_front.png", P.STYLE])
        if AGAIN or not os.path.exists(stem + "_sheet_painted.png"):
            codex(key, P.SHEET.format(what=what, materials=mats, name="{name}"), stem + "_sheet_painted.png", [stem + "_views.png", stem + "_front_painted.png"])
        project(key)
    except Exception as e:  # noqa: BLE001
        print("FAILED", key, str(e)[-500:], flush=True)


def sheet(out, keys, after):
    c, n = 480, 5
    im = Image.new("RGB", (n * c, ((len(keys) - 1) // n + 1) * (c + 18)), "white")
    d = ImageDraw.Draw(im)
    for i, k in enumerate(keys):
        p = os.path.join(T, k + ("_after.png" if after else "_views.png"))
        if os.path.exists(p):
            im.paste(Image.open(p).convert("RGB").resize((c, c), Image.LANCZOS), (i % n * c, i // n * (c + 18) + 18))
        d.text((i % n * c + 4, i // n * (c + 18) + 3), k, fill="black")
    im.save(out)


if __name__ == "__main__":
    step, rest = sys.argv[1], [a for a in sys.argv[2:] if not a.startswith("--")]
    AGAIN = "--again" in sys.argv
    if step == "sheet":
        sheet(rest[0], rest[1:], "--after" in sys.argv)
    else:
        keys = rest or [k for k in WHAT if os.path.exists(os.path.join(T, k + ".fbx"))]
        if step == "paint" and not AGAIN:
            keys = [k for k in keys if not os.path.exists(os.path.join(T, k + "_after.png"))]
        with cf.ThreadPoolExecutor(6 if step in ("views", "project") else int(os.environ.get("JOBS", "4"))) as ex:
            for k, f in [(k, ex.submit({"views": views, "project": project}.get(step, paint), k)) for k in keys]:
                try:
                    f.result()
                except Exception as e:  # noqa: BLE001
                    print("FAILED", k, str(e)[-400:], flush=True)
