"""What Lemp chooses from: every changed piece of the 20 cycles sits on one card. Pieces that only work together (a set's armour, the
levels of one tower in one skin) share a card, so that an old one never stands beside a new one of the same family.
  python cards.py            lists the cards (and pieces without one)"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
CYC = os.path.join(ROOT, "art", "cycles")
KEEP = set(json.load(open(os.path.join(HERE, "keep_live.json")))) if os.path.exists(os.path.join(HERE, "keep_live.json")) else set()
SETS = "Brambleguard Cinderforge Hearthwatch Lanternwood Moonstone Riftkeeper Rimewarden Suncrest".split()
WEAPONS = ("sword_long", "sword_great", "sword_twin", "bow", "staff", "wrench")
GROUPS = ["Surface and stones", "Armour sets on the hero", "Weapons", "First armour and bags", "Defenders", "Defender skins", "Monsters and bosses", "Pets",
          "Forest map", "Lava map", "Crystal map", "Outpost and Plaza", "Icons"]
TOWER = {"ballista": "Ballista", "barricade": "Oak Barricade", "bloom": "Venom Bloom", "drum": "War Drum", "flame": "Flame Cannon", "frost": "Frost Crystal", "guard": "Guard Post",
         "lantern": "Hex Lantern", "prism": "Sun Prism", "ranger": "Ranger", "sower": "Thorn Sower", "storm": "Storm Obelisk", "gale": "Gale Totem", "hive": "Hornet Hive"}
SKIN = {"frostfall": "Frostfall", "scrapworks": "Scrapworks"}
UNIT = {"piercerballista": "Piercer Ballista", "titanballista": "Titan Ballista", "ironoakwall": "Ironoak Wall", "phoenixcannon": "Phoenix Cannon", "blizzardcrystal": "Blizzard Crystal",
        "winterheart": "Winter Heart", "volleyranger": "Volley Ranger", "skybreakerobelisk": "Skybreaker Obelisk", "tempestobelisk": "Tempest Obelisk"}
NAME = {
    "boss_goblin_king_rigged": "Goblin King", "boss_molten_golem_rigged": "Molten Golem", "boss_shadow_queen_rigged": "Shadow Queen", "crypt_skeleton": "Crypt Skeleton",
    "enemy_goblin_rigged": "Goblin", "enemy_imp_rigged": "Ember Imp", "enemy_shade_rigged": "Shade", "guard_post_guard": "Guard of the Guard Post", "hub_training_dummy": "Training dummy",
    "gear_chestplate": "First chest plate", "gear_crown": "First crown", "gear_goggles": "Goggles", "gear_hat_wizard": "Wizard hat", "gear_helm": "First helmet", "gear_hood": "First hood",
    "gear_mail": "First mail shirt", "gear_pack": "Backpack", "gear_quiver": "Quiver", "gear_tunic": "First tunic",
    "pet_babydragon": "Baby Dragon", "pet_crystalowl": "Crystal Owl", "pet_emberfox": "Ember Fox", "pet_leafling": "Leafling", "pet_minigolem": "Mini Golem",
    "pet_mosskitten": "Moss Kitten", "pet_slimey": "Slimey", "pet_stonepup": "Stonepup", "pet_voiddrake": "Void Drake",
    "keep_coal": "Heap of coal", "keep_forge": "Forge", "keep_hero": "Hero statue", "keep_ring": "Stone ring of the arena", "keep_shop": "Shop", "keep_watchtower": "Watchtower",
    "plaza_counter": "Trading counter", "plaza_lantern": "Lantern", "plaza_lighthouse": "Lighthouse", "tree_dead": "Dead tree", "tree_oak": "Oak",
    "map_cave_crystals": "Cave crystals, first kind", "map_cave_crystals_b": "Cave crystals, second kind", "map_cave_lantern": "Cave lantern", "map_forest_mushrooms": "Mushrooms",
    "map_forest_outcrop": "Rock", "map_magma_brazier": "Fire bowl", "map_magma_forge": "Forge", "map_magma_spires": "Lava rocks, first kind", "map_magma_spires_b": "Lava rocks, second kind",
    "map_magma_wall": "Fence of dark iron",
    "arch": "Arch", "bridge": "Bridge", "face": "Wall front", "flags": "Flags", "furnace": "Furnace", "hoist": "Hoist", "low": "Low wall", "pad": "Building place", "pillar": "Pillar",
    "set": "Stones of the road's edge", "stairs": "Stairs", "tower": "Tower", "wall": "Wall",
}


def pieces():
    f = os.listdir(CYC)
    return sorted(({x[:-4] for x in f if x.endswith(".fbx")} | {x[:-10] for x in f if x.endswith("_paint.png")}) - KEEP)


def icon_name(n):
    for a in ("item_", "unit_", "tower_", "pet_", "reward_", "ab_", "egg_"):
        if n.startswith(a):
            n = n[len(a):] + {"egg_": " egg", "tower_": " tower"}.get(a, "")
    for k, v in {**UNIT, "bramblebarricade": "Bramble Barricade", "cindermortar": "Cinder Mortar", "emberranger": "Ember Ranger", "glaciercrystal": "Glacier Crystal",
                 "keenranger": "Keen Ranger", "longbowballista": "Longbow Ballista", "rimecrystal": "Rime Crystal", "siegeballista": "Siege Ballista", "starfallranger": "Starfall Ranger",
                 "staticobelisk": "Static Obelisk", "stonebarricade": "Stone Barricade", "thunderobelisk": "Thunder Obelisk", "blazecannon": "Blaze Cannon", "hexlantern": "Hex Lantern",
                 "manawell tower": "Mana Well tower", "longsword": "Long sword", "chestplate": "Chest plate"}.items():
        if n == k:
            return v
    n = n.replace("_", " ")
    return n[0].upper() + n[1:]


def cards():
    """[{id, group, title, kind, keys}] in the order of the page"""
    ks, out = pieces(), []
    left = set(ks)

    def add(id, group, title, kind, keys):
        keys = [k for k in keys if k in left]
        if keys:
            left.difference_update(keys)
            out.append(dict(id=id, group=group, title=title, kind=kind, keys=keys))
    out.append(dict(id="surface", group="Surface and stones", title="Matte instead of shiny", kind="surface", keys=[]))
    out.append(dict(id="stones", group="Surface and stones", title="Cut stones instead of white light", kind="stones", keys=[]))
    for s in SETS:
        low = s.lower()
        add("weapons_" + low, "Weapons", s + " weapons", "weapons", ["gear_%s_%s" % (w, low) for w in WEAPONS])
        add("set_" + low, "Armour sets on the hero", s, "worn", [k for k in ks if k.startswith("gear_") and k.endswith("_" + low)])
    add("weapons_first", "Weapons", "First weapons", "weapons", ["gear_" + w for w in WEAPONS])
    fam = {}
    for k in ks:
        m = re.match(r"tower_([a-z]+)_(l\d|root|thorn)(?:_(\w+))?$", k)
        if m:
            fam.setdefault((m[1], m[3] or ""), []).append(k)
    level = {"root": "Rootwall", "thorn": "Thornwall", "l1": "level 1", "l2": "level 2", "l3": "level 3"}
    for (t, sk), keys in sorted(fam.items(), key=lambda x: (x[0][1] != "", x[0][1] in SKIN, x[0][1], x[0][0])):
        ls = sorted(level[re.match(r"tower_[a-z]+_(l\d|root|thorn)", k)[1]] for k in keys)
        keys.sort(key=lambda k: level[re.match(r"tower_[a-z]+_(l\d|root|thorn)", k)[1]])
        title = UNIT.get(sk) or (SKIN[sk] + " " + TOWER[t] if sk else TOWER[t])
        n, w = [x[-1] for x in ls if x.startswith("level")], [x for x in ls if not x.startswith("level")]
        n = ["level%s %s" % ("s" if len(n) > 1 else "", ", ".join(n[:-2] + [" and ".join(n[-2:])]))] if n else []
        lv = ", ".join(n + w)
        add("tower_%s_%s" % (t, sk or "plain"), "Defender skins" if sk in SKIN else "Defenders", title + ", " + lv, "rows", keys)
    for k in ks:
        if k.startswith("mapkit_"):
            a, m = re.match(r"mapkit_(\w+)_(\w+)$", k).groups()
            add(k, {"forest": "Forest map", "magma": "Lava map", "crystal": "Crystal map"}[m], NAME[a], "rows", [k])
        elif k.startswith("map_"):
            add(k, {"forest": "Forest map", "magma": "Lava map", "cave": "Crystal map"}[k.split("_")[1]], NAME[k], "rows", [k])
        elif k in NAME:
            g = {"gear": "First armour and bags", "boss": "Monsters and bosses", "enemy": "Monsters and bosses", "crypt": "Monsters and bosses", "pet": "Pets", "guard": "Defenders",
                 "tree": "Forest map"}.get(k.split("_")[0], "Outpost and Plaza")
            add(k, g, NAME[k], "rows", [k])
    for f in sorted(os.listdir(os.path.join(CYC, "icons"))):
        n = f[:-4]
        if f.endswith(".png") and "icon " + n not in KEEP:
            out.append(dict(id="icon_" + n, group="Icons", title=icon_name(n), kind="icon", keys=["icon " + n]))
    out.sort(key=lambda c: GROUPS.index(c["group"]))
    return out, sorted(left)


if __name__ == "__main__":
    cs, rest = cards()
    for g in GROUPS:
        l = [c for c in cs if c["group"] == g]
        print("==", g, len(l))
        for c in l:
            print("  %-34s %-40s %s" % (c["id"], c["title"], " ".join(c["keys"]) if len(sys.argv) > 1 else len(c["keys"])))
    print(len(cs), "cards; pieces without a card:", rest)
