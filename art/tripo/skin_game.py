"""Game-ready steps for the tower skins (art/tripo/skins/<Theme>/<tower>/tripo.glb, from skin_tripo.sh), the same as the
live towers: glb_to_kit (one mesh, base centred, the live look's height, 1024 paint), then tower_game.py (the moving
part TowerLife needs, cut like the live tower's, its muzzle and a preview), then a phone render.
  python art/tripo/skin_game.py <Theme> [tower..]
  python art/tripo/skin_game.py sheet <Theme>      one set sheet per tower: painting | model | parts preview
Writes skins/<Theme>/<tower>/game/{tripo.fbx, tripo_paint_1024.png, final.fbx, final_preview.png, final_parts.json}."""
import json
import os
import re
import subprocess
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pipeline  # noqa: E402

# skins/<Theme>/ by default; SKIN_DIR=units: the summoned units' own looks, units/<UnitId>/ (unit_looks.py)
SKIN_DIR = os.environ.get("SKIN_DIR", "skins")

# (live LEVEL_LOOKS height, TowerShots kind, cut, part, env) - the cuts the live towers use (art/tripo/README.md)
SPEC = {
    "tower_ranger_l1": (11.36, "Ranger", None, None, {}), "tower_ranger_l2": (14.11, "Ranger", None, None, {}),
    "tower_ranger_l3": (14.12, "Ranger", None, None, {}),
    "tower_ballista_l1": (6.80, "Ballista", 0.55, "Skin_barrel", {"MUZZLE_END": "a"}),
    "tower_ballista_l2": (7.75, "Ballista", 0.35, "Skin_barrel", {"MIN_TOP": "0.60"}),   # (v2 2026-12-08: the whole head on its swivel turns - stock, pot, crank, bow; the frame's cap stays)
    "tower_ballista_l3": (6.55, "Ballista", 0.55, "Skin_barrel", {"SPLIT_X": "1", "MIN_TOP": "0.72"}),   # (two crossbows, each its own part; pieces must reach 0.72 H: deck planks turned with them, Lemp 2026-12-08)
    "tower_flame_l1": (5.54, "FlameCannon", 0.5, "Skin_barrel", {"CUT_MODE": "plane"}),
    "tower_flame_l2": (7.20, "FlameCannon", 0.5, "Skin_barrel", {"CUT_MODE": "plane", "MUZZLE_END": "b"}),
    "tower_flame_l3": (8.47, "FlameCannon", 0.55, "Skin_barrel", {"CUT_MODE": "plane"}),
    "tower_frost_l1": (9.82, "FrostCrystal", 0.75, "Skin_roof", {"CUT_MODE": "plane"}),
    "tower_frost_l2": (9.16, "FrostCrystal", 0.78, "Skin_roof", {"CUT_MODE": "plane"}),
    "tower_frost_l3": (10.83, "FrostCrystal", 0.75, "Skin_roof", {"CUT_MODE": "plane"}),
    "tower_storm_l1": (5.20, "StormObelisk", None, None, {}), "tower_storm_l2": (10.37, "StormObelisk", None, None, {}),
    "tower_storm_l3": (11.94, "StormObelisk", None, None, {}),
    "tower_barricade_l1": (4.65, "Barricade", None, None, {}), "tower_barricade_l2": (6.23, "Barricade", None, None, {}),
    "tower_barricade_thorn": (6.11, "Barricade", None, None, {}), "tower_barricade_root": (9.50, "Barricade", None, None, {}),
}


def build(theme, t):
    d = os.path.join(HERE, SKIN_DIR, theme, t)
    glb = os.path.join(d, "tripo.glb")
    if not os.path.exists(glb):
        return t, "no glb yet"
    game = os.path.join(d, "game")
    os.makedirs(game, exist_ok=True)
    h, kind, cut, part, env = SPEC[t]
    r = subprocess.run([pipeline.BLENDER, "-b", "-P", os.path.join(HERE, "ballista_l3", "glb_to_kit.py"), "--", glb, game,
                        "tripo", str(h), os.environ.get("TRIPO_TURN", "-90")], capture_output=True, text=True, errors="ignore")
    kit = [line for line in r.stdout.splitlines() if line.startswith("KIT")]
    if not kit:
        return t, "glb_to_kit failed: " + (r.stdout[-400:] + r.stderr[-300:]).replace("\n", " | ")
    Image.open(os.path.join(game, "tripo_paint.png")).resize((1024, 1024), Image.LANCZOS).save(
        os.path.join(game, "tripo_paint_1024.png"))
    plain = os.path.join(game, "tripo_plain.glb")
    if os.path.exists(plain):
        os.remove(plain)
    # a kit fixed by skin_fix.py (floating pieces dropped, weapon centred) is used instead of the plain kit
    kitf = os.path.join(game, "tripo_fix.fbx")
    kitf = kitf if os.path.exists(kitf) else os.path.join(game, "tripo.fbx")
    args = [pipeline.BLENDER, "-b", "-P", os.path.join(HERE, "tower_game.py"), "--", kitf,
            os.path.join(game, "final.fbx"), kind] + ([str(cut), part] if cut else [])
    r = subprocess.run(args, capture_output=True, text=True, errors="ignore", env={**os.environ, **env})
    mz = [line for line in r.stdout.splitlines() if line.startswith("MUZZLE")]
    if not mz:
        return t, "tower_game failed: " + (r.stdout[-400:] + r.stderr[-300:]).replace("\n", " | ")
    tris = sum(p["tris"] for p in json.load(open(os.path.join(game, "final_parts.json")))["parts"].values())
    # (renders from the kit fbx: final.fbx carries no texture path; the shape is the same)
    pipeline.render(kitf, d, "final")
    with open(os.path.join(d, "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- game-ready: {kit[0]}; {mz[0]}; {tris} tris\n")
    return t, f"{tris} tris, {mz[0]}"


def sheet(theme):
    """per tower: skins/<Theme>/<tower>/set_sheet.png (painting | model | moving part red, muzzle blue); per theme:
    skins/<Theme>/overview.png, every model's phone render in one grid"""
    rows = [t for t in SPEC if os.path.exists(os.path.join(HERE, SKIN_DIR, theme, t, "final_phone360.png"))]
    W = 360
    grid = Image.new("RGB", (W * 5, W * ((len(rows) + 4) // 5)), "#D8D8D8")
    gd = ImageDraw.Draw(grid)
    for i, t in enumerate(rows):
        d = os.path.join(HERE, SKIN_DIR, theme, t)
        m = Image.open(os.path.join(d, "final_phone360.png")).convert("RGBA").resize((W, W))
        bg = Image.new("RGBA", (W, W), "#D8D8D8")
        bg.alpha_composite(m)
        model = bg.convert("RGB")
        v = Image.open(os.path.join(d, "view_front.png")).convert("RGB").resize((W, W))
        p = Image.open(os.path.join(d, "game", "final_preview.png")).convert("RGB").resize((W, W))
        one = Image.new("RGB", (W * 3, W + 28), "#D8D8D8")
        for j, a in enumerate((v, model, p)):
            one.paste(a, (j * W, 28))
        ImageDraw.Draw(one).text((8, 8), f"{theme} {t.replace('tower_', '')}: painting | model | moving part + muzzle",
                                 fill="black")
        one.save(os.path.join(d, "set_sheet.png"))
        x, y = (i % 5) * W, (i // 5) * W
        grid.paste(model, (x, y))
        gd.text((x + 8, y + 8), t.replace("tower_", ""), fill="black")
    out = os.path.join(HERE, SKIN_DIR, theme, "overview.png")
    grid.save(out)
    print(out)


if __name__ == "__main__":
    if sys.argv[1] == "sheet":
        sheet(sys.argv[2])
    else:
        for t in sys.argv[2:] or list(SPEC):
            print(*build(sys.argv[1], t), flush=True)
