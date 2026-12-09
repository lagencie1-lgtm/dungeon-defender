"""Colour grade for a painted mastery banner (the towers' scripts/tower_grade.py, by material instead of by height:
a banner's pole and cloth share every height band). Renders the model at the picture's camera (the shape loop's
cam_az / cam_el / cam_dist), sorts the pixels of the picture and of the render into materials by hue (blue cloth,
wood, gold, cream emblem, dark iron), and multiplies every texel of the paint by its material's gain (picture mean /
render mean, raised to `strength`, kept within 0.7-1.3), so the cloth's blue, the wood's brown and the brass match the
picture's. Then a light unsharp mask gives back the crisp painted edges the projection softens.
Run: python scripts/mastery_grade.py <tier> [strength=0.8]   (rewrites <model>_paint.png, keeps <model>_ungraded.png)"""
import colorsys
import json
import os
import shutil
import subprocess
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLENDER = sorted(__import__("glob").glob(r"C:\Program Files\Blender Foundation\Blender 5.*\blender.exe"))[-1]
CLASSES = ["blue", "wood", "gold", "cream", "dark"]


def classify(rgb):
    """rgb: float array (..., 3) in 0..1 -> class index per pixel"""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx, mn = rgb.max(-1), rgb.min(-1)
    v, s = mx, (mx - mn) / np.maximum(mx, 1e-4)
    h = np.zeros_like(v)
    d = np.maximum(mx - mn, 1e-4)
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    out = np.full(v.shape, 4)                                    # dark (iron, shadow)
    out[(s < 0.28) & (v >= 0.55)] = 3                            # cream
    out[(h >= 190) & (h <= 270) & (s >= 0.2) & (v >= 0.12)] = 0  # blue cloth
    out[(h < 32) | (h > 330)] = np.where(v[(h < 32) | (h > 330)] >= 0.12, 1, 4)   # wood (red-brown, orange-brown)
    out[(h >= 32) & (h < 62) & (s >= 0.35) & (v >= 0.35)] = 2   # gold, brass, rope
    out[(s < 0.28) & (v >= 0.55)] = 3
    out[v < 0.12] = 4
    return out


def means(rgb, cls, mask):
    res = {}
    for i, name in enumerate(CLASSES):
        m = mask & (cls == i)
        if m.sum() > 200:
            res[name] = rgb[m].mean(0)
    return res


def main():
    tier = sys.argv[1]
    strength = float(sys.argv[2]) if len(sys.argv) > 2 else 0.8
    fbx = os.path.join(ROOT, "art", "models", f"mastery_{tier}.fbx")
    picture = os.path.join(ROOT, "art", "ref3d", f"mastery_{tier}.png")
    P = json.load(open(os.path.join(ROOT, "art", "blender", "params", f"mastery_{tier}.json")))
    paint, keep = fbx[:-4] + "_paint.png", fbx[:-4] + "_ungraded.png"
    shutil.copy(paint, keep)
    Image.open(keep).convert("RGB").filter(ImageFilter.UnsharpMask(radius=2, percent=55, threshold=2)).save(keep)
    render = fbx[:-4] + "_grade_render.png"
    shutil.copy(keep, paint)
    subprocess.run([BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "render_match.py"), "--", fbx, render,
                    str(P.get("cam_az", -130)), str(P.get("cam_el", 15)), "512"], capture_output=True,
                   env=dict(os.environ, HTD_DIST=str(P.get("cam_dist", 3.0))))
    pic = np.asarray(Image.open(picture).convert("RGB").resize((512, 512))).astype(float) / 255
    ren = np.asarray(Image.open(render).convert("RGBA")).astype(float) / 255
    want = means(pic, classify(pic), pic.min(-1) < 238 / 255)
    have = means(ren[..., :3], classify(ren[..., :3]), ren[..., 3] > 0.8)
    gains = {}
    for name in CLASSES:
        if name in want and name in have:
            gains[name] = np.clip((want[name] / np.maximum(have[name], 1e-3)) ** strength, 0.7, 1.3)
        else:
            gains[name] = np.ones(3)
    tex = np.asarray(Image.open(keep).convert("RGB")).astype(float) / 255
    cls = classify(tex)
    gain = np.stack([gains[CLASSES[i]] for i in range(len(CLASSES))])[cls]
    # (soften the gain map a little so a stroke that crosses two classes does not get a hard seam)
    g_img = Image.fromarray((np.clip(gain / 1.3, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5))
    gain = np.asarray(g_img).astype(float) / 255 * 1.3
    out = np.clip(tex * gain, 0, 1)
    Image.fromarray((out * 255).astype(np.uint8)).save(paint)
    # the champion's gold sheet (the gold-trim rule: a smooth flat gold, never repainted): the same gold gain, so the
    # trim and the fittings are the picture's bright gold, still flat
    gold = fbx[:-4] + "_paint_gold.png"
    if os.path.exists(gold):
        flat = fbx[:-4] + "_ungraded_gold.png"
        if not os.path.exists(flat) or os.path.getmtime(flat) < os.path.getmtime(fbx):
            shutil.copy(gold, flat)
        gt = np.asarray(Image.open(flat).convert("RGB")).astype(float) / 255
        Image.fromarray((np.clip(gt * gains["gold"], 0, 1) * 255).astype(np.uint8)).save(gold)
        print("GRADED", gold)
    os.remove(render)
    print("GRADED", paint)
    for name in CLASSES:
        print(f"  {name}: gain {gains[name][0]:.2f}/{gains[name][1]:.2f}/{gains[name][2]:.2f}"
              + (f"  picture {np.round(want[name] * 255).astype(int).tolist()} render {np.round(have[name] * 255).astype(int).tolist()}"
                 if name in want and name in have else ""))


if __name__ == "__main__":
    main()
