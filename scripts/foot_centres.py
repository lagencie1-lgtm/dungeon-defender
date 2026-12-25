"""Where each scenery model touches the ground, from the audit's numbers (scripts/asset_audit.py meshes -> tools/audit/meshes.txt).
Writes src/shared/FootCentres.luau. Models are placed by the middle of their box; a lantern whose lamp hangs out to one
side, or a tree whose crown leans, then stands with its post beside its spot. With these numbers the post itself
stands on the spot (2026-12-25, the 20 cycles). Run: python scripts/foot_centres.py"""
import math, pathlib, re
ROOT = pathlib.Path(__file__).resolve().parent.parent
# (only things that stand on their own foot; the building kit has measured boxes of its own, shared/MapKit)
TAKE = ("tree_oak tree_oak_b tree_oak_c tree_dead map_cave_lantern map_forest_lantern map_forest_mushrooms map_forest_outcrop "
        "map_cave_crystals map_cave_crystals_b map_magma_spires map_magma_spires_b map_magma_wall mapkit_arch_crystal mapkit_arch_forest "
        "mapkit_pillar_crystal mapkit_pillar_magma mapkit_tower_forest mapkit_wall_forest crystal_cluster keep_lantern keep_field_bush "
        "keep_hero keep_quests plaza_lantern plaza_lectern plaza_board").split()
rows = {}
for line in (ROOT / "tools/audit/meshes.txt").read_text("utf8", "replace").splitlines():
    m = re.match(r".*MESH (\S+) size (\S+) (\S+) (\S+) points \d+ faces \d+ foot (\S+) (\S+) width (\S+) (\S+) tilt (\S+) (\S+)", line)
    if m and m[1] in TAKE:
        h = float(m[3])
        x, z, w, d = [float(v) / h for v in m.groups()[4:8]]
        a, b = [abs(math.tan(math.radians(float(v)))) for v in m.groups()[8:10]]
        rows[m[1]] = [x, z, w / 2, d / 2, min(a * w + b * d, 0.05)]
out = ["-- Written by scripts/foot_centres.py (measured on the live meshes): the middle of what touches the ground, from the middle",
       "-- of the model's box (x right, z back), half its width and depth (w, d), and how much higher one side of a crooked",
       "-- foot sits than the other (t: that much has to go into the ground); all in shares of the model's height.",
       "return {"]
for k in sorted(rows):
    x, z, w, d, t = rows[k]
    out.append(f"\t{k} = {{ x = {x:.4f}, z = {z:.4f}, w = {w:.4f}, d = {d:.4f}, t = {t:.4f} }},")
(ROOT / "src/shared/FootCentres.luau").write_text("\n".join(out) + "\n}\n", "utf8", newline="\n")
print(len(rows), "of", len(TAKE), "missing", set(TAKE) - set(rows))
