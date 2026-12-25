"""The trials list of the 20 cycles: every mesh in art/cycles, in its own new paint (<key>_paint.png beside it) or in the paint that
is live now. The hero and the towers wear them in the pictures; nothing is uploaded.
  python scripts/cycle_trials.py out.json [regex]"""
import concurrent.futures as cf, json, os, re, shutil, sys
import redo_trials as R
C = os.path.join(R.ROOT, "art", "cycles")
art = open(os.path.join(R.ROOT, "src", "shared", "Art.luau"), encoding="utf-8").read()
LIKE = {"gear_sleeve_": "gear_bracer_"}        # (new pieces without a live model: their height comes from this one)


def paint_of(k):
    for q in (k, k.replace("padl", "padr")):
        if os.path.exists(os.path.join(C, q + "_paint.png")):
            return "art/cycles/%s_paint.png" % q
    m = re.search(r'\bpaint_%s = "(\d+)"' % k, art)
    return "rbxassetid://" + m[1] if m else None


def one(k):
    src, dst = os.path.join(C, k + ".fbx"), os.path.join(R.T, k + ".fbx")
    if not os.path.exists(dst) or open(src, "rb").read() != open(dst, "rb").read():
        shutil.copy(src, dst)
    p = os.path.join(R.T, k + "_paint.png")
    if not os.path.exists(p):       # (redo_trials wants one to read; the list gets the right one below)
        from PIL import Image
        Image.new("RGB", (8, 8), "white").save(p)
    keep = open(p, "rb").read()
    e = R.one(k)
    open(p, "wb").write(keep)
    like = k
    for a, b in LIKE.items():
        like = like.replace(a, b)
    e.update(name="new_" + k, like=like, worn=k, texture=paint_of(k))
    return e


if __name__ == "__main__":
    keys = sorted(f[:-4] for f in os.listdir(C) if f.endswith(".fbx") and re.search(sys.argv[2] if len(sys.argv) > 2 else ".", f))
    with cf.ThreadPoolExecutor(6) as ex:
        out = list(ex.map(one, keys))
    print(len(out), "trials; without paint:", [e["name"] for e in out if not e["texture"]])
    json.dump(out, open(sys.argv[1], "w"), indent=1)
