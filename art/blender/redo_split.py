"""Makes the pieces of art/redo ready for the game: the parts the code colours or turns become their own objects.
  c_255_255_255     the gem of a weapon or guard, the string of a bow (HeroService gives it the weapon's rarity colour)
  Skin_crystal      the Outpost beacon's crystal (KeepLife lets it float)
  Skin_barrel, 2    the two crossbows of the Scrapworks Ballista 3 (TowerLife turns them; the first is the right one in the game,
                    Blender's -x)
  Skin_roof         the crystals of the Winterheart Frost Crystal 1
Pieces are found by their number among the loose pieces of the mesh (the order of the faces in the file).
Run: blender -b -P art/blender/redo_split.py            art/redo/<name>.fbx -> art/redo/game/<name>.fbx (all, or the names after --)"""
import glob
import os
import sys

import bpy

HERE = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC, OUT = os.path.join(HERE, "art", "redo"), os.path.join(HERE, "art", "redo", "game")
GEM = "c_255_255_255"
SPLIT = {
    "gear_staff": {GEM: [9]}, "gear_staff_lanternwood": {GEM: [8]}, "gear_staff_moonstone": {GEM: [9]},
    "gear_staff_cinderforge": {GEM: [46]}, "gear_staff_hearthwatch": {GEM: [17]},
    "gear_sword_long_moonstone": {GEM: [12, 13]}, "gear_sword_twin": {GEM: [10, 11]},
    "gear_sword_twin_hearthwatch": {GEM: [10, 11]}, "gear_sword_great_hearthwatch": {GEM: [14, 15]},
    "gear_wrench": {GEM: [16, 18]}, "gear_wrench_suncrest": {GEM: [17, 20]}, "gear_wrench_riftkeeper": {GEM: [14, 16]},
    "gear_greave_hearthwatch": {GEM: [19]}, "gear_greave_suncrest": {GEM: [19]}, "gear_bracer_suncrest": {GEM: [14]},
    "gear_cuisse_suncrest": {GEM: [28]}, "gear_bracer_lanternwood": {GEM: [13]}, "gear_cuisse_lanternwood": {GEM: [27]},
    "gear_bow_moonstone": {GEM: [102]}, "gear_bow": {GEM: "string"},
    "keep_ring": {GEM: [21, 23, 25, 27]},   # the four runes: OutpostKeep gives them the station's colour
    "keep_beacon": {"Skin_crystal": [227]},
    "tower_ballista_l3_scrapworks": {"Skin_barrel2": list(range(88, 96)), "Skin_barrel": list(range(78, 86))},
    "tower_frost_l1_winterheart": {"Skin_roof": list(range(84, 89))},
}


def loose(ob):
    me = ob.data
    by_vert = {}
    for p in me.polygons:
        for v in p.vertices:
            by_vert.setdefault(v, []).append(p.index)
    seen, out = set(), []
    for p in me.polygons:
        if p.index in seen:
            continue
        todo, group = [p.index], []
        seen.add(p.index)
        while todo:
            i = todo.pop()
            group.append(i)
            for v in me.polygons[i].vertices:
                for j in by_vert[v]:
                    if j not in seen:
                        seen.add(j)
                        todo.append(j)
        out.append(group)
    return out


def bow_string(ob):
    """the plain bow is one welded skin: its string is the thin line on the archer's side"""
    pts = [ob.matrix_world @ v.co for v in ob.data.vertices]

    def on(c):
        return 0.9 < c.z < 3.75 and abs(c.x - (0.135 + 0.122 * (c.z - 1.0))) < 0.055 and abs(c.y) < 0.09
    return [p.index for p in ob.data.polygons if all(on(pts[v]) for v in p.vertices)]


os.makedirs(OUT, exist_ok=True)
ONLY = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for path in sorted(glob.glob(os.path.join(SRC, "*.fbx"))):
    name = os.path.basename(path)[:-4]
    if ONLY and name not in ONLY:
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    for part, which in SPLIT.get(name, {}).items():
        body = bpy.data.objects["Body"]
        # (numbers count on the untouched mesh: later parts of the same piece come first in SPLIT)
        if which == "string":
            faces = bow_string(body)
        else:
            groups = loose(body)
            faces = [i for g in which for i in groups[g]]
        for ob in bpy.context.scene.objects:
            ob.select_set(ob == body)
        bpy.context.view_layer.objects.active = body
        me = body.data
        me.vertices.foreach_set("select", [False] * len(me.vertices))
        me.edges.foreach_set("select", [False] * len(me.edges))
        me.polygons.foreach_set("select", [False] * len(me.polygons))
        for i in faces:
            me.polygons[i].select = True
        before = set(bpy.context.scene.objects)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_mode(type="FACE")
        bpy.ops.mesh.separate(type="SELECTED")
        bpy.ops.object.mode_set(mode="OBJECT")
        new = next(o for o in bpy.context.scene.objects if o not in before)
        new.name = new.data.name = part
        box = [new.matrix_world @ v.co for v in new.data.vertices]
        print("PART", name, part, len(faces), "of", len(me.polygons) + len(faces),
              [round(max(v[k] for v in box) - min(v[k] for v in box), 2) for k in range(3)])
    names = sorted(o.name for o in bpy.context.scene.objects if o.type == "MESH")
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, name + ".fbx"), use_selection=False, apply_unit_scale=True,
                             global_scale=1.0, axis_forward="-Z", axis_up="Y", mesh_smooth_type="FACE", colors_type="SRGB")
    print("GAME", name, names)
