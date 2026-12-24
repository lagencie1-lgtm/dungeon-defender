"""Turns the painted pieces of tools/redo into a trials list for scripts/asset_gallery.py (nothing is uploaded).
  python scripts/redo_trials.py out.json [keys...]"""
import concurrent.futures as cf
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import prop_paint as P  # noqa: E402

T = os.path.join(ROOT, "tools", "redo")
ALIAS = {"map_camp": "map_camp"}


def one(k):
    src, out = os.path.join(T, k + ".fbx"), os.path.join(T, k + ".mesh")
    size = os.path.join(T, k + "_size.json")
    if not os.path.exists(out) or not os.path.exists(size) or os.path.getmtime(out) < os.path.getmtime(src):
        r = subprocess.run([P.BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "mesh_text.py"), "--", src, out], capture_output=True, text=True, encoding="utf-8", errors="ignore")
        m = re.search(r"SIZE\s+([\d.\-]+)[ ,]+([\d.\-]+)[ ,]+([\d.\-]+)", r.stdout)
        if not m:
            raise RuntimeError(k + r.stdout[-300:])
        json.dump([float(x) for x in m.groups()], open(size, "w"))
    if any(w in k for w in ("gear_hood", "gear_tunic", "tower_ballista")):      # the white corner for a part without paint
        from PIL import Image
        im = Image.open(os.path.join(T, k + "_paint.png")).convert("RGB")
        im.paste((250, 246, 235), (0, 0, 4, 4))
        im.save(os.path.join(T, k + "_paint.png"))
    e = {"name": "trial_" + k, "like": ALIAS.get(k, k), "mesh": "tools/redo/%s.mesh" % k, "texture": "tools/redo/%s_paint.png" % k, "size": json.load(open(size))}
    if k.startswith("tower_barricade_root"):
        e["tall"] = round(e["size"][1] / 9.5, 3)
    if re.match(r"gear_(bracer|cuisse|greave|hood|tunic)", k):
        e["worn"] = k
    return e


if __name__ == "__main__":
    keys = sys.argv[2:] or sorted(f[:-10] for f in os.listdir(T) if f.endswith("_after.png"))
    with cf.ThreadPoolExecutor(6) as ex:
        out = list(ex.map(one, keys))
    json.dump(out, open(sys.argv[1], "w"), indent=1)
    print(len(out), "trials")
