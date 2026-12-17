"""Phones draw a painted terrain material only with a TexturePack, a hidden, not-scriptable property that Open Cloud
place uploads never get (check-terrain-packs.ps1 refuses a publish without one). Studio bakes and uploads the pack by
itself when it opens a place holding a variant without one (measured 2026-12-10; a failure shows in its log as
"Failed to upload TexturePack"). Studio's auto-recovery copy (every 5 minutes) then holds the pack ids.

  python scripts/ground_bake.py build     tools/terrain-bake.rbxlx: only the variants that have no pack yet
  (open it in Studio under tools/studio.lock and wait for
   %LOCALAPPDATA%/Roblox/RobloxStudio/AutoSaves/terrain-bake_AutoRecovery_0.rbxl, about 5 minutes; close Studio)
  python scripts/ground_bake.py read      rojo syncback of that copy; each pack id into src/materials/*.model.json
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MATS = os.path.join(ROOT, "src", "materials")
TOOLS = os.path.join(ROOT, "tools")


def missing():
    out = {}
    for f in sorted(os.listdir(MATS)):
        props = json.load(open(os.path.join(MATS, f)))["properties"]
        if not props.get("TexturePack"):
            out[f[:-len(".model.json")]] = props
    return out


def build():
    import shutil
    import subprocess
    tmp = os.path.join(TOOLS, "terrain-bake-src")
    shutil.rmtree(tmp, ignore_errors=True)
    os.makedirs(os.path.join(tmp, "materials"))
    for name in missing():
        shutil.copy(os.path.join(MATS, name + ".model.json"), os.path.join(tmp, "materials"))
        print("to bake:", name)
    json.dump({"name": "terrain-bake", "tree": {"$className": "DataModel",
               "MaterialService": {"$path": "materials"}}}, open(os.path.join(tmp, "default.project.json"), "w"))
    path = os.path.join(TOOLS, "terrain-bake.rbxlx")
    subprocess.run([os.path.join(TOOLS, "rojo.exe"), "build", tmp, "-o", path], check=True)
    print("wrote", path)


def read(path):
    import shutil
    import subprocess
    tmp = os.path.join(TOOLS, "terrain-bake-src")
    subprocess.run([os.path.join(TOOLS, "rojo.exe"), "syncback", os.path.join(tmp, "default.project.json"),
                    "--input", path, "-y"], check=True)
    for name in missing():
        got = os.path.join(tmp, "materials", name + ".model.json")
        uri = json.load(open(got))["properties"].get("TexturePackContent") if os.path.exists(got) else None
        if uri and re.match(r"^rbxassetid://[1-9]\d*$", uri):
            f = os.path.join(MATS, name + ".model.json")
            data = json.load(open(f))
            data["properties"]["TexturePack"] = uri
            json.dump(data, open(f, "w"), indent=2)
            print("baked", name, uri)
        else:
            print("STILL NO PACK:", name)


if __name__ == "__main__":
    if sys.argv[1] == "build":
        build()
    else:
        read(sys.argv[2] if len(sys.argv) > 2 else os.path.expandvars(r"%LOCALAPPDATA%\Roblox\RobloxStudio\AutoSaves\terrain-bake_AutoRecovery_0.rbxl"))
