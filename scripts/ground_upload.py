"""Uploads the round 5 ground paintings (scripts/ground_paint.py) as NEW Roblox image assets: colour, normal and
roughness map each, and writes src/materials/HTD_<name>.model.json. Never patches an existing asset.
The TexturePack (baked by Studio, needed on phones) is filled in afterwards: scripts/ground_bake.py.

  python scripts/ground_upload.py [name ...]
Ids land in art/textures/ground_ids.json (a name that has ids is skipped).
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import upload_art  # noqa: E402

TEX = os.path.join(ROOT, "art", "textures")
IDS = os.path.join(TEX, "ground_ids.json")
MATS = os.path.join(ROOT, "src", "materials")
# painting -> (terrain base material, studs per tile)
VARIANTS = {
    "t_road_ash": ("Cobblestone", 10.0),
    "t_road_clay": ("Cobblestone", 10.0),
    "t_road_forest": ("Cobblestone", 11.0),
    "t_far_canopy": ("LeafyGrass", 36.0),
}


def main():
    ids = json.load(open(IDS)) if os.path.exists(IDS) else {}
    user = upload_art.creator_user_id()
    os.makedirs(upload_art.SMALL, exist_ok=True)
    for name in sys.argv[1:] or list(VARIANTS):
        got = ids.setdefault(name, {})
        for field, suffix in (("ColorMap", ""), ("NormalMap", "_n"), ("RoughnessMap", "_r")):
            if got.get(field):
                continue
            src = os.path.join(TEX, name + suffix + ".png")
            small = os.path.join(upload_art.SMALL, name + suffix + ".png")
            upload_art.shrink(src, small, 1024)
            decal = upload_art.upload(small, name + suffix, user)
            got[field] = "rbxassetid://" + str(upload_art.image_id_for(decal))
            print("uploaded", name + suffix, "->", got[field], flush=True)
            json.dump(ids, open(IDS, "w"), indent=2)
        base, studs = VARIANTS[name]
        path = os.path.join(MATS, f"HTD_{name}.model.json")
        old = json.load(open(path))["properties"] if os.path.exists(path) else {}
        props = {"BaseMaterial": base, "ColorMap": got["ColorMap"], "NormalMap": got["NormalMap"],
                 "RoughnessMap": got["RoughnessMap"], "StudsPerTile": studs}
        if old.get("TexturePack"):
            props["TexturePack"] = old["TexturePack"]
        json.dump({"className": "MaterialVariant", "properties": props}, open(path, "w"), indent=2)
        print("wrote", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
