"""The hero dressed in Blender the way the last photo run dressed it in the game (WORN lines in its log).
  python scripts/dress.py <log> <Set> <out.jpg> [--views front,back,left,right,feet,knees,chest,shoulder,hand] [--hide regex]
                          [--poke "outer:inner,outer:inner"] [--use key=file.fbx[=paint] ...] [--old]
--old: the pieces that are live now (tools/audit/sources.json) in the same boxes, to see only what the mesh changed."""
import argparse, json, os, re, subprocess, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cycle_trials as C  # noqa: E402
import redo_trials as R  # noqa: E402

A = argparse.ArgumentParser(); A.add_argument("log"); A.add_argument("set"); A.add_argument("out")
A.add_argument("--views", default="front,back,right,feet,knees,chest"); A.add_argument("--hide", default=""); A.add_argument("--poke", default="")
A.add_argument("--use", nargs="*", action="extend", default=[]); A.add_argument("--old", action="store_true"); A.add_argument("--legs", default=""); A.add_argument("--shoe", type=float, default=0); A.add_argument("--w", type=int, default=700)
a = A.parse_args()
use = {u.split("=")[0]: u.split("=")[1:] for u in a.use}
GLOW = {"Brambleguard": (.62, .85, .3), "Cinderforge": (1, .5, .15), "Hearthwatch": (1, .75, .25), "Lanternwood": (1, .85, .45), "Moonstone": (.85, .92, 1), "Riftkeeper": (.65, .3, 1), "Rimewarden": (.45, .85, 1), "Suncrest": (1, .85, .3)}
parts = []
for line in open(a.log, encoding="utf-8", errors="ignore"):
    m = re.search(r"WORN %s (\S+) ([-\d. ]+)$" % a.set, line.strip())
    if not m: continue
    v = [float(q) for q in m[2].split()]
    key, _, obj = m[1].partition("/")
    p = dict(key=key, size=v[:3], cf=v[3:])
    if obj:
        src = os.path.join(C.C, key + ".fbx")
        if key in use: src = use[key][0]
        elif a.old or not os.path.exists(src): src = C.SOURCES.get(key, [None])[0]
        if not src: print("no file for", key); continue
        p.update(fbx=src, obj="glow" if obj.startswith("c_255") else "Body")
        if p["obj"] == "glow": p.update(color=GLOW[a.set], glow=True)
        else:
            q = use[key][1] if key in use and len(use[key]) > 1 else C.paint_of(key)
            p["paint"] = os.path.join(R.ROOT, q) if q and not q.startswith("rbx") else None
    elif re.search("Hand|Head$", key) and "Handle" not in key:
        p["color"] = (.98, .9, .45)
        if key == "Head": p["size"] = [q * .88 for q in p["size"]]
    else: continue
    parts.append(p)
if a.legs:      # (the fit of knees and shins tried here before it goes into HeroService: the shin guard ends on the boot, the thigh guard in the shin guard)
    SHIN, FOOT, KNEE = [float(q) for q in a.legs.split(",")]
    body = {}
    for line in open(a.log, encoding="utf-8", errors="ignore"):
        m = re.search(r"WORN %s ((?:Left|Right)(?:LowerLeg|UpperLeg|Foot|UpperArm|LowerArm)) ([-\d. ]+)$" % a.set, line.strip())
        if m: v = [float(q) for q in m[2].split()]; body[m[1]] = (np.array(v[:3]), np.array(v[3:6]), np.array(v[6:]).reshape(3, 3))
    for side in ("Left", "Right"):
        for kind, limb, nxt in (("gear_greave", "LowerLeg", "Foot"), ("gear_cuisse", "UpperLeg", "LowerLeg"), ("gear_sleeve", "UpperArm", "LowerArm")):
            s, c, r = body[side + limb]; s2, c2, r2 = body[side + nxt]
            up = r[:, 1]; d = float((c2 - c) @ up)
            low = d - s2[1] / 2 + FOOT * s2[1] if nxt == "Foot" else (d + s2[1] / 2 - s[1] / 2) / 2 - KNEE * s[0]      # (where it ends, from the limb's middle: a little below the joint)
            mine = [q for q in parts if q["key"].startswith(kind) and np.linalg.norm(np.array(q["cf"][:3]) - c) < 0.6 + abs(c[0]) * 0 and (q["cf"][0] < 0) == (c[0] < 0)]
            if not mine: continue
            b = next(q for q in mine if q["obj"] == "Body"); h0, c0 = b["size"][1], np.array(b["cf"][:3])
            top = s[1] / 2; h1 = top - low; wide = (SHIN * s[0] / b["size"][0], SHIN * s[2] / b["size"][2]) if kind == "gear_greave" else (1, 1)
            c1 = c + up * (top + low) / 2
            for q in mine:
                rel = r.T @ (np.array(q["cf"][:3]) - c0)
                rel = rel * np.array([wide[0], h1 / h0, wide[1]])
                q["cf"][:3] = list(c1 + r @ rel); q["size"] = [q["size"][0] * wide[0], q["size"][1] * h1 / h0, q["size"][2] * wide[1]]
            print("LEG", side, kind, "height %.2f -> %.2f" % (h0, h1), "width %.2f" % b["size"][0])
if a.shoe:      # (the low boot in the tall one's box: the same sole, less high)
    for q in parts:
        if "boot" in q["key"] and q.get("obj") == "Body":
            r = np.array(q["cf"][3:]).reshape(3, 3); h = q["size"][1]; h1 = h * a.shoe
            q["cf"][:3] = list(np.array(q["cf"][:3]) - r[:, 1] * (h - h1) / 2); q["size"][1] = h1
    parts = [q for q in parts if not ("boot" in q["key"] and q.get("obj") == "glow")]
at = lambda k, d=(0, 0, 0): next((q["cf"][:3] for q in parts if re.search(k, q["key"])), d)
foot = min(q["cf"][1] - q["size"][1] / 2 for q in parts)
mid = [0, foot + 2.9, 0]
hand, arm = at("^RightHand"), at("gear_padr")
V = dict(front=([-3.2, mid[1] + 1.6, -7.4], mid, 45), back=([3.2, mid[1] + 1.6, 7.4], mid, 45), right=([8, mid[1] + 1.2, 0], mid, 45),
         left=([-8, mid[1] + 1.2, 0], mid, 45), feet=([-2, foot + 2.4, -4.2], [0, foot + 1, 0], 45), feetback=([2, foot + 2.4, 4.2], [0, foot + 1, 0], 45),
         knees=([-1.2, foot + 1.6, -4.6], [0, foot + 1.5, 0], 32), kneeside=([4.6, foot + 1.6, -1], [0, foot + 1.3, 0], 32), chest=([-1.2, foot + 4.4, -4.2], [0, foot + 3.6, 0], 40),
         kneeback=([1.4, foot + 1.9, 4.4], [0, foot + 1.6, 0], 30), shoulder=([4.2, foot + 4.8, -2.4], [arm[0], foot + 3.9, 0], 32), shoulderback=([3.6, foot + 4.8, 3.6], [arm[0], foot + 3.9, 0], 32), hand=([hand[0] + 1.6, hand[1] + 1, hand[2] - 3.4], hand, 42))
T = os.path.join(R.T, "dress"); os.makedirs(T, exist_ok=True)
tag = re.sub(r"\W", "", os.path.basename(a.out))
views = [v for v in a.views.split(",") if v]
shots = [dict(out=os.path.join(T, "%s_%s.png" % (tag, v)), **{"from": V[v][0], "to": V[v][1], "fov": V[v][2]}, w=a.w, h=int(a.w * 1.14)) for v in views]
job = os.path.join(T, tag + ".json")
json.dump(dict(parts=parts, shots=shots, hide=[a.hide] if a.hide else [], poke=[q.split(":") for q in a.poke.split(",") if q]), open(job, "w"))
r = subprocess.run([R.P.BLENDER, "-b", "-P", os.path.join(R.ROOT, "art", "blender", "dress.py"), "--", job], capture_output=True, text=True, encoding="utf-8", errors="ignore")
print("\n".join(q for q in r.stdout.splitlines() if re.match("POKE|NO PART|Traceback|.*Error", q)), r.stderr[-1500:] if "Traceback" in r.stderr or "Traceback" in r.stdout else "")
if views:
    ims = [Image.open(q["out"]).convert("RGB") for q in shots]
    n = min(3, len(ims)); w, h = ims[0].size; o = Image.new("RGB", (w * n, h * ((len(ims) + n - 1) // n)))
    for i, im in enumerate(ims): o.paste(im, (i % n * w, i // n * h))
    o.save(a.out, quality=90)
print(len(parts), "parts ->", a.out)
