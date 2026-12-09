"""Phones draw a painted terrain material only with a TexturePack, and only Roblox Studio bakes one: it uploads the
pack when a place holding the MaterialVariant is saved to Roblox (the pack is a hidden, not-scriptable property;
Open Cloud place uploads carry none, see check-terrain-packs.ps1).

  python scripts/ground_bake.py build            tools/terrain-bake.rbxlx: only the variants that have no pack yet
  (in Studio: open it, File > Publish to Roblox As... > a NEW place, then File > Save to File As...
   tools/terrain-bake-saved.rbxlx)
  python scripts/ground_bake.py read [file]      copies each baked TexturePack id into src/materials/*.model.json
"""
import json
import os
import re
import sys
import xml.etree.ElementTree as ET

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
    root = ET.parse(path).getroot()
    want = missing()
    for item in root.iter("Item"):
        if item.get("class") != "MaterialVariant":
            continue
        props = item.find("Properties")
        name = props.find("string[@name='Name']").text
        uri = props.find("Content[@name='TexturePackContent']/uri")
        if name in want and uri is not None and re.match(r"^rbxassetid://[1-9]\d*$", uri.text or ""):
            f = os.path.join(MATS, name + ".model.json")
            data = json.load(open(f))
            data["properties"]["TexturePack"] = uri.text
            json.dump(data, open(f, "w"), indent=2)
            print("baked", name, uri.text)
            want.pop(name)
    for name in want:
        print("STILL NO PACK:", name)


if __name__ == "__main__":
    if sys.argv[1] == "build":
        build()
    else:
        read(sys.argv[2] if len(sys.argv) > 2 else os.path.join(TOOLS, "terrain-bake-saved.rbxlx"))
