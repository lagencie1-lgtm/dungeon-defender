"""Uploads the Trading Plaza (Harbour Bazaar) models that won their blind judge to Roblox, the same way as
art/tripo_maps/upload.py, but named after the piece itself ("plaza_ship", not "map_plaza_ship") so PlazaLayout's
model names find them. Ids go to art/plaza/plaza_ids.json; `wire` writes Art.Models / Art.Textures "paint_<name>".
  python art/plaza/upload.py list | upload [names..] | wire
"""
import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("maps_upload", os.path.join(HERE, "..", "tripo_maps", "upload.py"))
U = importlib.util.module_from_spec(spec)
spec.loader.exec_module(U)

U.HERE = HERE
U.IDS = os.path.join(HERE, "plaza_ids.json")
U.WORK = os.path.join(U.ROOT, "tools", "art-upload", "plaza")
U.FORCED = {}
_manifest = U.manifest


def manifest():
    out = []
    for e in _manifest():
        e["name"] = e["name"][len("map_"):]
        out.append(e)
    return out


U.manifest = manifest

if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "list":
        for e in manifest():
            print(e["name"], e["label"], e["score"], e["tris"], "tris")
    elif cmd == "upload":
        U.upload(sys.argv[2:])
    elif cmd == "wire":
        U.wire()
