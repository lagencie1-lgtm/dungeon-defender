"""The trials list of the 20 cycles: every mesh in art/cycles, in its own new paint (<key>_paint.png beside it) or in the paint that
is live now. The hero and the towers wear them in the pictures; nothing is uploaded.
  python scripts/cycle_trials.py out.json [regex]"""
import concurrent.futures as cf, json, os, re, shutil, subprocess, sys
from PIL import Image
import redo_trials as R
sys.path.insert(0, os.path.join(R.ROOT, "art", "blender"))
import gem_jobs as J  # noqa: E402
C = os.path.join(R.ROOT, "art", "cycles")
SOURCES = json.load(open(os.path.join(R.ROOT, "tools", "audit", "sources.json")))
art = open(os.path.join(R.ROOT, "src", "shared", "Art.luau"), encoding="utf-8").read()
LIKE = {"gear_sleeve_": "gear_bracer_", "gear_shoe_": "gear_boot_"}        # (new pieces without a live model: their height comes from this one)


def paint_of(k):
    k = k.replace("gear_shoe_", "gear_boot_")          # (the low boot wears the tall one's paint)
    for q in (k, k.replace("padl", "padr")):
        if os.path.exists(os.path.join(C, q + "_paint.png")):
            return "art/cycles/%s_paint.png" % q
    # (a live paint's asset id stays white on a trial's local mesh: the same picture from this computer)
    # (the sets' paints that went live, their backs repainted on 14 and 15 December, are only in the helm-fit folder)
    for f in [] if any(q.startswith("art/redo") for q in SOURCES.get(k, [])) else SOURCES.get(k, []):
        q = "../dd-helm-fit/%s/final_paint.png" % os.path.dirname(f)
        if f.startswith("art/tripo/sets/") and os.path.exists(os.path.join(R.ROOT, q)) and k.split("_")[-1] in f.lower():
            return q
    if k in J.GEMS:
        return os.path.relpath(J.jobs([k])[0]["paint"], R.ROOT).replace("\\", "/")
    for f in sorted(SOURCES.get(k, []), key=lambda f: k + ".fbx" not in f):
        d, b = os.path.dirname(f), os.path.splitext(os.path.basename(f))[0]
        for q in (d + "/final_paint.png", "%s/%s_paint_1024.png" % (d, b), d + "/tripo_paint_1024.png", "%s/%s_paint.png" % (d, b), "%s/%s_paint.jpg" % (os.path.dirname(d), b)):
            if os.path.exists(os.path.join(R.ROOT, q)):
                return q
    m = re.search(r'\bpaint_%s = "(\d+)"' % k, art)
    return "rbxassetid://" + m[1] if m else None


def only_paint(k):
    small, big = os.path.join(R.T, "c_%s_paint.png" % k), os.path.join(C, k + "_paint.png")
    if not os.path.exists(small) or os.path.getmtime(small) < os.path.getmtime(big):
        Image.open(big).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(small)
    return dict(name="new_" + k, like=k, worn=k, texture="tools/redo/c_%s_paint.png" % k)


def one(k):
    if not os.path.exists(os.path.join(C, k + ".fbx")):      # (the live model in a new paint)
        return only_paint(k)
    src, out, glow, note = [os.path.join(R.T, "c_" + k + x) for x in (".fbx", ".mesh", "_glow.mesh", ".json")]
    new = os.path.join(C, k + ".fbx")
    if not os.path.exists(new):
        new = os.path.join(R.T, k + ".fbx")            # (a moving monster keeps its live model, only its paint is new)
    if not os.path.exists(note) or not os.path.exists(src) or open(src, "rb").read() != open(new, "rb").read():
        shutil.copy(new, src)
        r = subprocess.run([R.P.BLENDER, "-b", "-P", os.path.join(R.ROOT, "art", "blender", "mesh_text.py"), "--", src, out, glow], capture_output=True, text=True, encoding="utf-8", errors="ignore")
        got = {m[0]: [float(x) for x in m[1].split()] for m in re.findall(r"^(SIZE|BODY|GLOW) ([-\d. ]+)", r.stdout, re.M)}
        if "SIZE" not in got:
            raise RuntimeError(k + r.stdout[-300:])
        json.dump(got, open(note, "w"))
    got = json.load(open(note))
    like = k
    for a, b in LIKE.items():
        like = like.replace(a, b)
    e = dict(name="new_" + k, like=like, worn=k, mesh="tools/redo/c_%s.mesh" % k, texture=paint_of(k), size=got.get("BODY", got["SIZE"])[:3])
    if not e["texture"].startswith("rbxassetid:"):       # (big paints made small once: Studio reads them all at the start)
        small, big = os.path.join(R.T, "c_%s_paint.png" % k), os.path.join(R.ROOT, e["texture"])
        if not os.path.exists(small) or os.path.getmtime(small) < os.path.getmtime(big) or got.get("paint") != e["texture"]:
            im = Image.open(big).convert("RGB")
            im.resize((1024, 1024), Image.LANCZOS).save(small)
            got["paint"] = e["texture"]; json.dump(got, open(note, "w"))
        e["texture"] = "tools/redo/c_%s_paint.png" % k
    if "GLOW" in got:
        e.update(at=got["BODY"][3:], glow="tools/redo/c_%s_glow.mesh" % k, glowsize=got["GLOW"][:3], glowat=got["GLOW"][3:])
    return e


if __name__ == "__main__":
    files = os.listdir(C)
    keys = sorted({f[:-4] for f in files if f.endswith(".fbx")} | {f[:-10] for f in files if f.endswith("_paint.png")})
    keys = [k for k in keys if re.search(sys.argv[2] if len(sys.argv) > 2 else ".", k)]
    with cf.ThreadPoolExecutor(6) as ex:
        out = list(ex.map(one, keys))
    print(len(out), "trials; without paint:", [e["name"] for e in out if not e["texture"]])
    json.dump(out, open(sys.argv[1], "w"), indent=1)
