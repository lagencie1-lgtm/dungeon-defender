"""Uploads the Trading Plaza (Harbour Bazaar) models to Roblox as NEW assets, the same way as art/tripo_maps/upload.py,
but named after the piece itself ("plaza_ship", not "map_plaza_ship") so PlazaLayout's model names find them.
Ids go to art/plaza/plaza_ids.json; `wire` writes Art.Models <name> and Art.Textures paint_<name>.

Which pieces go up: every piece whose best result has keep=true, plus FORCED below.
FORCED: Lemp's pick on 2026-12-11 ("Upload 8 now, redo later"): the 8 first-round pieces go in below the judge bar
(Codex limit until Dec 14 stopped the redo); the stall stays a grey stand-in. A redo that passes replaces them later.
  python art/plaza/upload.py list | upload [names..] | wire
"""
import importlib.util
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("maps_upload", os.path.join(HERE, "..", "tripo_maps", "upload.py"))
U = importlib.util.module_from_spec(spec)
spec.loader.exec_module(U)

U.HERE = HERE
U.IDS = os.path.join(HERE, "plaza_ids.json")
U.WORK = os.path.join(U.ROOT, "tools", "art-upload", "plaza")

FORCED = {k: "mv35" for k in ("plaza_ship", "plaza_lighthouse", "plaza_gate", "plaza_counter", "plaza_lectern",
                              "plaza_board", "plaza_lantern", "plaza_crates")}


def result(pid, lab):
    for p in (os.path.join(HERE, pid, lab + "_result.json"), os.path.join(HERE, pid, "v1", lab + "_result.json")):
        if os.path.exists(p):
            return json.load(open(p))
    return None


def manifest():
    out = {}
    for pid in sorted(os.listdir(HERE)):
        d = os.path.join(HERE, pid)
        if not pid.startswith("plaza_") or not os.path.isdir(d):
            continue
        best = None
        for f in os.listdir(d):
            if f.endswith("_result.json"):
                r = json.load(open(os.path.join(d, f)))
                if r.get("keep") and (best is None or U.total(r) > U.total(best[1])):
                    best = (f[: -len("_result.json")], r)
        if best is None and pid in FORCED:
            best = (FORCED[pid], result(pid, FORCED[pid]))
        if best is None:
            continue
        lab, r = best
        g = os.path.join(d, "game")
        out[pid] = {"name": pid, "label": lab, "score": round(U.total(r), 1) if r else None,
                    "tris": r.get("tris") if r else None,
                    "fbx": os.path.join(g, lab + ".fbx"), "paint": os.path.join(g, lab + "_paint.png")}
    return list(out.values())


U.manifest = manifest

if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "list":
        for e in manifest():
            ok = os.path.exists(e["fbx"]) and os.path.exists(e["paint"])
            print("ok " if ok else "MISSING", e["name"], e["label"], e["score"], e["tris"], "tris")
    elif cmd == "upload":
        U.upload(sys.argv[2:])
    elif cmd == "wire":
        U.wire()
