"""Shape loop for the tower mastery banners (docs/tower-pipeline.md step 4, for art/blender/mastery_banner.py): builds
the outline only (HTD_FAST), renders it at the picture's angle and tries every size a few percent bigger and smaller,
keeping what overlaps the picture art/ref3d/mastery_<tier>.png better, with smaller steps each round. The camera's
azimuth and elevation are searched too (the painting's angle is not known exactly); the layout rules below may not
be broken by the search. Result: art/blender/params/mastery_<tier>.json (camera in "cam_az", "cam_el").
  python scripts/mastery_fit.py <veteran|champion> [rounds=3]"""
import json
import shutil
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLENDER = sorted(__import__("glob").glob(r"C:\Program Files\Blender Foundation\Blender 5.*\blender.exe"))[-1]
H = 360

FREE = ["pole", "spike", "collar_h", "collar_w", "cap_h", "cap_w", "bar_z", "bar_h", "bar_left", "bar_right",
        "cloth_x0", "cloth_x1", "cloth_top", "cloth_bottom", "sag"]


def layout_ok(p):
    """the banner's layout, never broken by the outline search: the cloth hangs under the bar and inside its length,
    clear of the pole; the bar sits under the cap; the cloth is at least 1.5 x as tall as wide"""
    w = p["cloth_x1"] - p["cloth_x0"]
    return (p["cloth_x0"] >= p["pole"] / 2 + 0.05 and p["cloth_x1"] <= p["bar_right"] - 0.08
            and p["cloth_top"] <= p["bar_z"] - 0.05 and p["bar_z"] + p["bar_h"] / 2 <= p["pole_top"] + 0.02
            and (p["cloth_top"] - p["cloth_bottom"]) >= 1.1 * w and 0.15 <= p["pole"] <= 0.5 and p["sag"] >= 0.0)


def mask_target(path):
    a = np.asarray(Image.open(path).convert("RGB")).min(axis=2) < 238
    return norm(a)


def norm(m):
    ys, xs = np.nonzero(m)
    m = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    w = max(1, round(m.shape[1] * H / m.shape[0]))
    return np.asarray(Image.fromarray(m.astype(np.uint8) * 255).resize((w, H))) > 127


def iou(a, b):
    w = max(a.shape[1], b.shape[1]) + 20
    A, B = np.zeros((H, w), bool), np.zeros((H, w), bool)
    A[:, (w - a.shape[1]) // 2:(w - a.shape[1]) // 2 + a.shape[1]] = a
    B[:, (w - b.shape[1]) // 2:(w - b.shape[1]) // 2 + b.shape[1]] = b
    return (A & B).sum() / max(1, (A | B).sum())


def build(tier, p, folder, name="m"):
    pj = os.path.join(folder, name + ".json")
    json.dump(p, open(pj, "w"))
    fbx = os.path.join(folder, name + ".fbx")
    subprocess.run([BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "mastery_banner.py"), "--", fbx, tier, pj],
                   capture_output=True, env=dict(os.environ, HTD_FAST="1"))
    return fbx


def render(fbx, az, el, folder, dist=3.0):
    png = os.path.join(folder, "r.png")
    if os.path.exists(png):
        os.remove(png)
    subprocess.run([BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "parts_render.py"), "--", fbx, png, str(az), str(el),
                    "384", "persp", "lit"], capture_output=True, env=dict(os.environ, HTD_GREY="1", HTD_DIST=str(dist)))
    return norm(np.asarray(Image.open(png).convert("RGBA"))[:, :, 3] > 40)


def main():
    tier = sys.argv[1]
    rounds = int(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2].isdigit() else 3
    target = mask_target(os.path.join(ROOT, "art", "ref3d", f"mastery_{tier}.png"))
    saved = os.path.join(ROOT, "art", "blender", "params", f"mastery_{tier}.json")
    folder = tempfile.mkdtemp(prefix=f"mfit_{tier}_")
    r = subprocess.run([BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "mastery_banner.py"), "--", "x.fbx", tier],
                       capture_output=True, text=True, env=dict(os.environ, HTD_PARAMS_ONLY="1"))
    p = json.loads(next(ln for ln in r.stdout.splitlines() if ln.startswith("PARAMS "))[7:])
    p.setdefault("cam_az", -125.0)
    p.setdefault("cam_el", 15.0)
    p.setdefault("cam_dist", 3.0)
    fbx = build(tier, p, folder)
    # the camera first: a coarse sweep (azimuth, elevation, distance = how strong the perspective is)
    best_cam, best = (p["cam_az"], p["cam_el"], p["cam_dist"]), -1
    if "--nosweep" not in sys.argv:
        for az in range(-148, -99, 6):
            for el in (15, 22, 30):
                for dist in (1.8, 2.4, 3.0):
                    s = iou(target, render(fbx, az, el, folder, dist))
                    if s > best:
                        best, best_cam = s, (az, el, dist)
    else:
        best = iou(target, render(fbx, best_cam[0], best_cam[1], folder, best_cam[2]))
    p["cam_az"], p["cam_el"], p["cam_dist"] = best_cam
    print(f"camera {best_cam} IoU {best * 100:.1f}%", flush=True)
    step = 0.08
    for rnd in range(rounds):
        improved = False
        for key in FREE + ["cam_az", "cam_el", "cam_dist"]:
            for sign in (1, -1):
                q = dict(p)
                if key == "cam_az":
                    q[key] = p[key] + sign * 40 * step
                elif key == "cam_el":
                    q[key] = p[key] + sign * 25 * step
                elif key == "cam_dist":
                    q[key] = max(1.5, p[key] * (1 + sign * step * 2))
                else:
                    q[key] = p[key] * (1 + sign * step) if abs(p[key]) > 0.05 else p[key] + sign * step * 0.5
                if not layout_ok(q):
                    continue
                f = fbx if key.startswith("cam") else build(tier, q, folder, "t")
                s = iou(target, render(f, q["cam_az"], q["cam_el"], folder, q["cam_dist"]))
                if s > best + 0.002:
                    best, p, improved = s, q, True
                    if not key.startswith("cam"):
                        shutil.copy(f, fbx)
                    print(f"round {rnd} {key} -> {p[key]:.3f}  IoU {best * 100:.1f}%", flush=True)
                    break
        step *= 0.6 if not improved else 0.85
        json.dump({k: round(v, 4) for k, v in p.items()}, open(saved, "w"), indent=1)
        print(f"round {rnd} done: IoU {best * 100:.1f}%, step {step:.3f}", flush=True)


if __name__ == "__main__":
    main()
