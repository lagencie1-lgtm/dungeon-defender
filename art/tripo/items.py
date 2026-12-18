"""Every model of the Tripo batch (Lemp 2026-12-06: "make all the bad models in tripo", new monsters for maps 4 and 5,
a detector tower). One entry per model: what it is (for Codex and the judge), its painting (remakes) or a written
brief (new models: Codex paints the hero painting first), its height in studs and how to build the live model.
Used by art/tripo/pipeline.py."""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REF = os.path.join(ROOT, "art", "ref3d")
BL = os.path.join(ROOT, "art", "blender")

TOWER_WHAT = {
    "ranger": "the Ranger tower: a wooden archer watchtower on a stone base with a shingled roof",
    "flame": "the Flame Cannon tower: a squat stone and iron fire cannon emplacement",
    "frost": "the Frost Crystal tower: a stone plinth carrying big glowing blue ice crystals",
    "storm": "the Storm Obelisk tower: a stone obelisk with purple storm crystals and brass rings",
    "ballista": "the Ballista tower: a round stone bastion with wooden crossbows on top",
}
HEIGHT = {("ranger", 1): 11.36, ("ranger", 2): 14.11, ("ranger", 3): 14.12, ("flame", 1): 5.54, ("flame", 2): 7.20,
          ("flame", 3): 8.47, ("frost", 1): 9.82, ("frost", 2): 9.16, ("frost", 3): 10.83, ("storm", 1): 5.20,
          ("storm", 2): 10.37, ("storm", 3): 11.94, ("ballista", 1): 6.80, ("ballista", 2): 7.75}

ITEMS = {}


def add(id, **kw):
    kw.setdefault("group", "misc")
    kw.setdefault("painting", os.path.join(ROOT, "art", "tripo", id, "hero.png"))
    ITEMS[id] = dict(id=id, **kw)


# --- towers (remakes; Ballista level 3 is done: art/tripo/ballista_l3) ---
for kind in ("ranger", "flame", "frost", "storm", "ballista"):
    for level in (1, 2, 3):
        if (kind, level) not in HEIGHT:
            continue
        extra = ("- leave out the archer figure: the platform is empty (the archer is a separate model)\n"
                 if kind == "ranger" else "")
        add(f"tower_{kind}_l{level}", group="tower", kind="tower",
            what=f"{TOWER_WHAT[kind]}, level {level} of 3", painting=os.path.join(REF, f"tower_{kind}_l{level}.png"),
            height=HEIGHT[(kind, level)], extra=extra,
            live=[os.path.join(BL, f"tower_{kind}_detail.py"), "{fbx}", str(level)])
add("ranger_archer", group="tower", kind="figure", what="the hooded ranger archer who stands on the Ranger tower, "
    "holding a bow", painting=os.path.join(REF, "archer", "ranger_archer.png"), height=3.4,
    extra="- a neutral standing A-pose: arms slightly away from the body, the bow held in the left hand pointing down "
          "beside the leg, not in front of the body\n",
    live=[os.path.join(BL, "ranger_archer.py"), "{fbx}", "body"])

# --- the new detector tower: Hex Lantern, sees invisible monsters ---
LANTERN = ("the Hex Lantern tower, which reveals invisible monsters: a {size} on a {base}, with a big glowing "
           "{glow} lantern of brass and glass on top, giving off soft spirit-revealing light. {more}")
for level, (size, base, glow, more, h) in enumerate([
        ("short dark-wood post with a brass bracket arm", "small round stone footing with grass tufts",
         "teal-green", "Simple and humble, one lantern hanging from the arm.", 6.0),
        ("taller carved wooden post with brass bands", "square cut-stone plinth with a little rune slab",
         "teal-green", "The lantern is larger with a pointed brass cap and a ring of small floating rune stones.", 8.0),
        ("tall stone and dark-wood spire with brass filigree", "wide octagonal stone base with rune slabs",
         "bright teal-green", "A grand lantern with a crown-shaped brass cap, a big all-seeing eye-shaped crystal "
         "inside it, and three small floating lantern orbs around it.", 10.0)], start=1):
    add(f"tower_lantern_l{level}", group="lantern", kind="tower", height=h, new=True,
        what=f"the Hex Lantern tower, level {level} of 3",
        brief=LANTERN.format(size=size, base=base, glow=glow, more=more) +
        " Same hand-painted look, palette and building materials as the game's other towers (stone, dark wood, "
        "brass, cream).", style_refs=[os.path.join(REF, "tower_storm_l2.png"), os.path.join(REF, "tower_ranger_l2.png")])

# --- the loadout batch (Lemp 2026-12-18: "add a lot of towers ... income towers ... keep the styling fit to our goblin
# tower defense game"): five new defenders, three levels each; (what it is, design per level, height in studs) ---
NEW_TOWERS = {
    "well": ("the Mana Well, a defender that makes mana instead of attacking", [
        ("a small round fieldstone well with a plain dark-wood crossbeam on two posts and a brass bucket on a rope, "
         "filled to the brim with softly glowing violet mana water", 5.5),
        ("a wider fieldstone well with a little shingled roof on two carved posts and a brass crank wheel; the violet "
         "mana water glows brighter and three chunky violet crystals grow from the rim", 6.5),
        ("a grand well: an octagonal cut-stone basin with brass rune bands, a pointed shingled roof with a brass "
         "finial, one big glowing violet mana orb resting in a brass cradle over the water, and chunky violet crystals "
         "around the base", 8.0)]),
    "drum": ("the War Drum, a defender that makes the defenders near it shoot faster", [
        ("one big kettle war drum of dark wood with a cream hide skin and brass rivets on a low wooden trestle, two "
         "thick drumsticks lying on the skin, one small red pennant on a short pole behind it", 5.0),
        ("a bigger war drum on a square stone and timber platform, with two red banners on poles at its back corners "
         "and brass bands round the drum", 6.0),
        ("a huge war drum on a round cut-stone dais under a carved dark-wood arch; two big curled brass war horns are "
         "mounted on the arch and two long red banners hang from it", 7.5)]),
    "catapult": ("the Boulder Catapult, a siege defender that lobs boulders a long way", [
        ("a small wooden catapult bolted onto a square fieldstone footing: a stout timber frame, one throwing arm "
         "pulled back with a round grey boulder in its wooden scoop, rope windings and brass caps", 7.0),
        ("a sturdier catapult on a cut-stone footing with an iron-bound frame, a thick throwing arm with a brass "
         "bound scoop holding a big boulder, and a neat stack of three boulders beside it", 8.0),
        ("a mighty counterweight trebuchet on a wide stone bastion: a tall timber A-frame with brass fittings, a "
         "heavy stone counterweight box, a long arm with a big boulder in its sling cup, and a boulder stack", 9.5)]),
    "bloom": ("the Venom Bloom, a plant defender that spits poison", [
        ("one fat closed bulb flower, purple outside with a bright green puckered mouth, on a thick green stalk with "
         "two broad leaves, growing out of a round dark-wood planter tub with brass bands", 5.0),
        ("a taller plant with two bulb heads on curling stalks, bright green drops on their mouths, broad leaves and "
         "curled vines, in a bigger carved planter that stands on a ring of fieldstones", 6.5),
        ("a towering plant with three bulb heads, the middle one opened like a star round a glowing green sac, thick "
         "thorny vines wrapped round a stone and brass planter, and a few chunky spotted mushrooms at its foot", 8.5)]),
    "sower": ("the Thorn Sower, a defender that throws piles of thorns onto the road", [
        ("a wooden seed thrower: a stout barrel hopper with brass bands on a fieldstone footing, with one short "
         "wooden throwing arm ending in a scoop heaped with dark green spiky bramble balls", 5.5),
        ("a bigger barrel hopper wrapped in thorny bramble vines, with two throwing arms and scoops of bramble balls, "
         "on a cut-stone footing", 6.5),
        ("a tall dark-wood silo hopper with big brass gears and a three-armed thrower on top, each arm with a scoop "
         "of bramble balls, overgrown with thick thorn vines and a few red rose-hip berries", 8.0)]),
    # the second batch (2026-12-18): beam, wind, swarm and road guards
    "prism": ("the Sun Prism, a defender that burns one monster with a sunbeam that keeps getting stronger", [
        ("one big cut crystal prism, clear with a warm golden core, held upright in a brass ring on top of a short "
         "round fieldstone pillar with dark-wood bracing", 6.0),
        ("a taller cut-stone pillar with a bigger golden crystal prism in a brass gimbal ring, and two small "
         "polished brass mirror dishes on arms that point at the prism", 7.0),
        ("a tall stone and brass sun tower: a great golden crystal prism in a double brass ring at the top, three "
         "polished brass mirror dishes round it, and bands of sun-gold runes down the cut-stone shaft", 8.5)]),
    "gale": ("the Gale Totem, a defender that blows monsters back along the road with gusts of wind", [
        ("a stout carved dark-wood totem pole with one big friendly wind-spirit face with puffed cheeks and a round "
         "blowing mouth, brass bands and a small brass weather vane on top, on a round fieldstone footing", 5.5),
        ("a taller totem pole with two stacked carved wind faces, teal cloth streamers tied under a brass weather "
         "vane with four little wind cups, on a cut-stone footing", 6.5),
        ("a tall totem of three stacked carved wind faces on a round cut-stone dais, with a pair of carved wooden "
         "wings at its shoulders, a big brass wind wheel on top and long teal streamers", 8.0)]),
    "hive": ("the Hornet Hive, a defender whose hornet swarm chases flying monsters first", [
        ("one big round papery hornet hive with a dark round entrance hole, striped in honey amber and cream, "
         "hanging from a dark-wood post with a crossbeam on a fieldstone footing", 5.5),
        ("two round hornet hives hanging from a sturdier timber frame with brass caps and a little shingled roof, "
         "amber honey dripping from the lower one, on a cut-stone footing", 6.5),
        ("a hive tower: three large round hornet hives stacked round a thick tree-trunk post with brass bands, a "
         "pointed shingled roof on top, golden honeycomb plates between the hives and a warm amber glow in the "
         "entrance holes", 8.0)]),
    "guard": ("the Guard Post, a defender whose guards stand on the road and hold monsters back", [
        ("a small wooden sentry box with a pointed shingled roof and a red pennant, with a spear rack holding two "
         "spears and one round wooden shield with a brass boss leaning against it, on a fieldstone footing", 5.5),
        ("a sentry hut with a small railed lookout platform on its roof, two red banners, a brass bell under the "
         "eaves and a rack of spears and round shields, on a cut-stone footing", 6.5),
        ("a little stone guardhouse with a dark-wood upper floor and a crenellated top, a curled brass horn on the "
         "roof, two long red banners down its front and a rack of shields and spears beside the door", 8.0)]),
}
for kind, (what, levels) in NEW_TOWERS.items():
    for level, (design, h) in enumerate(levels, start=1):
        add(f"tower_{kind}_l{level}", group="loadout", kind="tower", height=h, new=True,
            what=f"{what}, level {level} of 3",
            brief=design + ". One solid building on its own footing, no people or creatures. Same hand-painted look, "
            "palette and building materials as the game's other towers (fieldstone, dark wood, brass, cream)."
            + (" The last picture is this same tower at level 1: this is its upgraded form, so keep its shapes, "
               "colours and materials and make it clearly bigger and richer." if level > 1 else ""),
            # (levels 2 and 3 see the level 1 painting, so the three read as one tower growing)
            style_refs=[os.path.join(REF, "tower_storm_l2.png"), os.path.join(REF, "tower_ranger_l2.png")]
            + ([os.path.join(ROOT, "art", "tripo", f"tower_{kind}_l1", "hero.png")] if level > 1 else []))

# --- pets (remakes of the batch2 paintings) ---
for pet in ("babydragon", "crystalowl", "emberfox", "glowbug", "leafling", "minigolem", "mosskitten", "phoenix",
            "slimey", "starunicorn", "stonepup", "voiddrake"):
    add(f"pet_{pet}", group="pet", kind="pet", what=f"a cute companion pet: the {pet}",
        painting=os.path.join(REF, "batch2", f"pet_{pet}.png"), height=2.5,
        # the live pets: hand-built with the sculpt kit (Art.Models pet_*), the Baby Dragon has its own script
        live=[os.path.join(BL, "pet_dragon.py"), "{fbx}"] if pet == "babydragon" else
        [os.path.join(BL, "pets_hand.py"), "{fbx}", pet])

# --- new monsters for maps 4 and 5 (Lemp 2026-12-06: flying ones, invisible ones) ---
MONSTER_STYLE = [os.path.join(REF, "goblin.png"), os.path.join(REF, "imp.png"), os.path.join(REF, "boss_goblin_king.png")]
POSE = ("Full body, standing in a neutral A-pose facing the viewer (arms slightly away from the body), feet or claws "
        "on the ground; nothing held in front of the body.")
WINGS = ("Full body facing the viewer, wings spread wide and flat to the sides, legs hanging below, as if hovering; "
         "nothing in front of the body.")
for id, what, brief, rig, h in [
    ("bat_swarmling", "Bat Swarmling, a small fast flying monster of the Stormspire Cliffs",
     "A small round bat-like critter, fluffy slate-blue body, oversized ears, big bright yellow eyes, tiny fangs, "
     "leathery purple wings with a faint storm-blue edge. Cute but mischievous. " + WINGS, "avian", 2.5),
    ("storm_wyvern", "Storm Wyvern, a flying monster of the Stormspire Cliffs",
     "A lean young wyvern dragon, two legs and two big wings (no arms), slate-blue scales, a cream belly, a jagged "
     "crest of glowing purple-blue lightning crystals down its back and tail tip, small horns, fierce but kid-friendly "
     "face. " + WINGS, "avian", 6.0),
    ("stone_gargoyle", "Stone Gargoyle, a flying monster of the Stormspire Cliffs that lands and turns to stone",
     "A chunky cold GREY-stone gargoyle (grey with a slate-blue tint, not pink or brown) with green mossy patches and cracks, stubby horns, a toothy grin, glowing amber eyes, "
     "broad stone bat wings, thick clawed hands, both legs hanging straight down under the hips with a clear gap "
     "between the clawed feet. " + WINGS, "avian", 5.0),
    ("kobold_bomber", "Kobold Bomber, a small runner that charges walls and explodes",
     "A small scrappy lizard-like kobold with orange-red scales, a big grin, a leather harness carrying a large round "
     "black bomb with a fizzing fuse strapped on its BACK (not in its hands), goggles pushed up high on its forehead "
     "above the brow, big expressive eyes and a toothy grin clearly visible. " + POSE,
     "biped", 3.5),
    ("cliff_ogre", "Cliff Ogre, a slow heavy club-wielding giant",
     "A huge hulking ogre with grey-blue skin, a big belly, tiny head with an underbite and two tusks, a fur and "
     "leather loincloth, iron arm bands. In its right hand a VERY LONG KNOTTED WOODEN CLUB (plain brown timber, no metal, "
     "no gems), so LONG that its thick knobbly head RESTS ON THE GROUND beside its right foot (the club is longer than the ogre's whole leg, from fist to floor), with a thick uneven knobbly end, hanging down outside the right leg. " + POSE,
     "biped", 9.0),
    ("thunder_roc", "Thunder Roc, the giant storm monster boss of the Stormspire Cliffs",
     # (2026-12-13, round 5: the eagle boss read as "just a big bird": a storm BEAST that only has a raptor's outline)
     "A huge fantasy STORM BEAST boss, clearly a monster and not a real bird: a heavy armoured head like a horned "
     "dragon-griffin with a short thick golden hooked beak, two big curved storm-iron horns and a jagged crest of "
     "glowing violet lightning crystals; a massive deep chest and shoulders covered in dark slate-blue storm-iron "
     "armour plates with glowing electric-blue rune cracks; feathers only as dark storm-cloud tufts at the neck; big "
     "wings whose bony arms end in claws, the wing membranes made of dark thunder-cloud with crackling lightning veins "
     "(not feathered); two thick clawed legs with heavy golden talons; a "
     "short armoured tail ending in a lightning-crystal club; glowing electric-blue eyes under a fierce brow. Imposing, "
     "chunky, kid-friendly menace. " + WINGS, "avian", 14.0),
    ("phantom", "Phantom, an invisible ghost of the Sunken Crypt (only special towers reveal it)",
     "A floating hooded ghost with a tattered pale teal-white cloak whose hem ends in three thin curling wisps that "
     "taper to sharp points (no legs, no blunt lobes), two glowing "
     "cyan eyes in a dark hood, small ghostly hands with long fingers held out to the sides. Spooky but not scary. "
     "Full body facing the viewer, hovering, arms slightly out to the sides.", "biped", 6.0),
    ("veil_goblin", "Veil Goblin, a cloaked goblin assassin of the Sunken Crypt that turns invisible",
     "A lean sneaky goblin with green-grey skin, a dark slate-grey hooded cloak with a shimmering cold teal edge (dark purple only as a small accent), a scarf over "
     "the mouth, sharp narrow eyes, two small curved daggers sheathed on the belt (not in hands). Lean, long torso, "
     "slim tapered sleeves, arms relaxed low at the sides: a sneaky assassin, not a caster. " + POSE,
     "biped", 4.5),
    ("wisp", "Wisp, a small invisible flying spirit of the Sunken Crypt",
     "A small floating spirit flame, a round glowing pale-cyan core with a simple cute face (two dark eyes), wrapped "
     "in swirling ghostly blue-green flame wisps, a plump round 3D body (round from the side too), ending in ONE "
     "tapered curling flame tail behind it (no feet or nubs), a few tiny sparks close to the body. Full body facing the "
     "viewer, hovering.", "others", 2.5),
    ("crypt_skeleton", "Crypt Skeleton, a skeleton warrior that gets back up once",
     "A chunky cartoon skeleton warrior, ivory bones, a cracked round skull with glowing green eye sockets, a dented "
     "rusty iron helmet, a torn dark-green tabard, a small round wooden shield strapped flat across its upper BACK, "
     "and in its RIGHT HAND a BIG BROAD RUSTY SWORD (clearly visible, a chunky blade as long as its leg, wide "
     "crossguard) held pointing down beside its leg, the tip just above the ground. " + POSE, "biped", 5.0),
    ("tomb_spider", "Tomb Spider, a big spider that webs towers",
     "A big low wide tomb spider, eight THICK legs, four on each side clearly spread out wide with staggered knees "
     "and feet, a low flat body (not tall) in cold dark slate-grey with dark purple only as small accents, a bone-white skull-like pattern on its abdomen, a cluster of glowing cold teal-green eyes, small fangs, fuzzy tufts on its legs. Standing on all eight legs "
     "facing the viewer.", "octopod", 4.5),
    ("lich", "the Lich, boss of the Sunken Crypt",
     "A tall skeletal sorcerer king, a skull with glowing teal eyes, a jagged dark-iron crown with green gems, long "
     "tattered black and dark slate robes with bone and dull gold trim (dark purple only as a small accent), cold teal-green ghost light, a bony hand holding a tall staff topped with a glowing "
     "green skull crystal (staff held upright at its side, not in front), a floating green spell book beside it. "
     "Imposing boss: a broad shoulder mantle, a wide flared tattered robe hem, feet planted apart. " + POSE, "biped", 13.0),
]:
    add(id, group="monster", kind="monster", what=what, brief=brief, rig=rig, height=h, new=True,
        style_refs=MONSTER_STYLE)

# --- the Guard Post's guard (2026-12-18, the second loadout batch): the figure that stands on the road and holds a
# monster. One static model, no rig: TowerService moves the whole figure (guardFigure / guardPose). ---
add("guard_post_guard", group="loadout", kind="figure", what="a town guard of the Guard Post defender, a friendly human "
    "soldier who blocks the road with shield and spear",
    brief="A stocky friendly human town guard (not a monster): a round steel kettle helmet with a brass rim, a warm red "
    "padded tabard over a chainmail shirt, a brown leather belt with a brass buckle, sturdy brown boots, a determined "
    "but kind face. A round wooden shield with a brass boss and rim is strapped to his LEFT forearm, held at his side; "
    "his RIGHT HAND holds a spear upright, its butt on the ground beside his right foot, its steel tip above his "
    "head. Chunky kid-friendly proportions like the ranger archer in the style picture: big head, short strong legs. "
    "Full body, standing straight and firm facing the viewer, feet on the ground; nothing held in front of the body.",
    height=3.6, new=True, style_refs=[os.path.join(REF, "archer", "ranger_archer.png"), os.path.join(REF, "tower_ranger_l2.png")])

# --- Outpost blacksmith (Lemp 2026-12-15, card: "Tripo smith plus dummy"): the forge keeper at the anvil, beside the
# Forge station. HubLayout.Smith places him once Art.Models.keep_smith has an id (nothing shows until then). ---
add("keep_smith", group="hub", kind="monster", what="the Outpost blacksmith, a friendly keeper working at the forge",
    brief="A stocky friendly dwarf-like blacksmith (human, not a monster): big bushy ginger beard tied with a brass ring, "
    "rosy cheeks, kind bright eyes under thick brows, bald head with a soot smudge, sleeves rolled up over strong forearms, "
    "a thick dark brown leather apron with a brass buckle over a cream linen shirt, heavy boots, leather gloves. "
    "In his RIGHT HAND a big iron forge hammer with a wooden handle, held DOWN at his side, head just above the ground "
    "beside his right foot (not raised, not in front of the body). Warm, welcoming, kid-friendly. " + POSE,
    rig="biped", height=6.5, new=True, style_refs=MONSTER_STYLE)

# --- Raid of the Week bosses (Lemp 2026-12-16, card: "brand-new raid bosses"; docs/raid.md). Each takes its map boss's
# place in the raid and must read at a glance as BIGGER and GRANDER than that map's normal boss, in the map's own
# colours. Config.Enemies OwnModel = these ids; until uploaded the raid boss wears its map boss's model. ---
for id, what, brief, rig, h in [
    ("raid_goblin_warlord", "Grubnak the Warlord, the raid boss of the Cursed Forest",
     "A huge battle-scarred goblin warlord, bigger and broader than the Goblin King: mossy green skin, a jutting lower "
     "jaw with two big tusks, one eye under a heavy iron eyepatch, a horned iron war helm with a tall red plume, "
     "mismatched heavy armour plates of dark iron and bronze strapped over a thick fur cloak, a war banner pole with "
     "tattered red goblin flags on its BACK, and in its RIGHT HAND a giant spiked wooden war club held DOWN beside its "
     "leg. Proud, loud, kid-friendly menace. " + POSE, "biped", 12.0),
    ("raid_forge_colossus", "the Forge Colossus, the raid boss of the Magma Fortress",
     "A towering walking forge golem, much bigger than the Molten Golem: a body of black iron plates riveted over "
     "glowing orange molten seams, a furnace door in the chest with fire behind its grate, two short smoking chimneys "
     "on the shoulders, a small head with a glowing slit visor, one arm ending in a huge anvil-shaped fist and the other "
     "in a giant blacksmith hammer, chains of glowing links hanging from the belt. Heavy, slow, imposing. " + POSE,
     "biped", 15.0),
    ("raid_prism_matriarch", "the Prism Matriarch, the raid boss of the Crystal Caves",
     "A tall regal crystal sorceress queen, grander than the Shadow Queen: a body of dark violet stone and flowing "
     "midnight robes, a high crown of big glowing prism crystals that split pale blue and pink light, crystal shards "
     "floating in a ring behind her shoulders, long elegant crystal-tipped fingers, glowing pale-blue eyes, a wide "
     "flared crystal-studded robe hem. Mysterious, elegant, kid-friendly menace. " + POSE, "biped", 12.0),
    ("raid_tempest_wyrm", "the Tempest Wyrm, the flying raid boss of the Stormspire Cliffs",
     "A great flying storm dragon, bigger and wilder than the Storm Roc: a long slate-blue armoured body with a pale "
     "belly, a horned head with a glowing electric-blue mane of crackling crystals, huge bat-like wings whose membranes "
     "are dark thunder-cloud with lightning veins, four clawed legs with golden talons, a long tail ending in a "
     "lightning-crystal blade, glowing electric-blue eyes. Majestic, kid-friendly menace. " + WINGS, "avian", 15.0),
    ("raid_bone_tyrant", "the Bone Tyrant, the raid boss of the Sunken Crypt",
     "A giant armoured skeleton tyrant, bigger than the Bone King: thick ivory bones, a horned skull with glowing "
     "teal-green eyes, a heavy jagged dark-iron crown, a rib cage armoured with dull gold and dark iron plates, a "
     "tattered dark teal royal cape, ghostly green chains hanging from the wrists, and in its RIGHT HAND a huge "
     "two-handed bone-and-iron greatsword held DOWN beside its leg, the tip just above the ground. " + POSE,
     "biped", 13.0),
]:
    add(id, group="monster", kind="monster", what=what, brief=brief, rig=rig, height=h, new=True,
        style_refs=MONSTER_STYLE)
add("raid_seal", group="monster", kind="prop", what="a Raid Seal, a magic rune stone the heroes break during a raid",
    brief="A waist-high standing rune stone, a rough grey-blue monolith with a rounded top, wrapped in a thin brass band, "
          "deep carved runes down its front that GLOW a clean near-white (the game tints the glow per raid), a bright "
          "glowing crack running down its middle, a few small rubble stones at its base. Chunky, readable from high "
          "above, kid-friendly. Shown on its own, standing upright.", height=4.0, new=True, style_refs=MONSTER_STYLE)

# --- hero gear (remakes of the primitive Blender gear, art/blender/gear.py; Codex paints the reference first) ---
GEAR_STYLE = [os.path.join(REF, "archer", "ranger_archer.png"), os.path.join(REF, "tower_ranger_l2.png")]
GLOWNOTE = (" The marked glowing part is painted a bright clean near-white with a soft glow (the game tints it with the "
            "item's rarity colour). Shown on its own, not worn, ")
for kind, what, brief, h in [
    ("sword_long", "a hero's longsword", "A sturdy longsword: dark leather-wrapped wooden grip, a round brass pommel, "
     "a chunky brass crossguard, a broad polished steel blade with a GLOWING fuller groove down its middle.", 4.6),
    ("sword_great", "a hero's two-handed greatsword", "A huge broad two-handed greatsword: long leather grip, big brass "
     "pommel, a wide winged brass crossguard, a very wide thick steel blade with a GLOWING fuller groove.", 6.6),
    ("sword_twin", "one of a hero's twin short swords", "A short light sword: wrapped grip, small brass guard, a slim "
     "slightly curved steel blade with a GLOWING fuller groove.", 3.4),
    ("staff", "a hero's magic staff", "A tall gnarled wooden staff with brass bands, three curling brass claws at the "
     "top holding a big round GLOWING orb.", 6.2),
    ("bow", "a hero's recurve bow", "A sturdy wooden recurve bow with a dark leather grip in the middle, brass tips on "
     "both limbs and a GLOWING bowstring.", 4.6),
    ("wrench", "a tinkerer hero's giant wrench", "A big chunky iron wrench with a wooden grip wrap, a round iron head "
     "and a GLOWING jaw piece.", 3.4),
    ("hat_wizard", "a hero's wizard hat", "A tall floppy purple wizard hat with a wide brim, a brass band and a small "
     "GLOWING star gem on the front of the band.", 1.75),
    ("helm", "a hero's knight helmet", "A round steel knight helmet with a dark visor slit, a brass ridge over the top, "
     "a brass rim and a short GLOWING plume at the back.", 1.8),
    ("hood", "a hero's ranger hood", "A soft green cloth ranger hood (open face, worn on the back and top of the "
     "head), a pointed peak at the back and a small GLOWING round clasp on top.", 1.5),
    ("crown", "a hero's crown", "A small golden crown band with six triangular points and three GLOWING round gems "
     "around the band.", 0.75),
    ("goggles", "a tinkerer hero's goggles", "A leather head strap with two round brass goggle rings and GLOWING "
     "round lenses.", 0.55),
    ("chestplate", "a hero's steel chestplate", "A steel chest armour with round steel shoulder pauldrons trimmed in "
     "brass, a dark leather belt with a brass buckle and a GLOWING round emblem on the chest.", 2.1),
    ("tunic", "a hero's ranger tunic", "A green cloth tunic body with a dark leather belt and brass buckle and a "
     "GLOWING round emblem on the chest.", 2.1),
    ("mail", "a hero's chain mail shirt", "A grey chain mail shirt with a brass collar ring, a dark leather belt with "
     "a brass buckle and a GLOWING round emblem on the chest.", 2.3),
    ("quiver", "a hero's arrow quiver", "A dark leather and wood quiver with a brass rim, three arrows sticking out "
     "of the top with GLOWING fletchings.", 3.2),
    ("pack", "a tinkerer hero's backpack", "A chunky wooden backpack with a brass lid, two iron tanks on its sides, "
     "a short iron pipe on top and a GLOWING round gauge on the back.", 2.4),
]:
    pose = ("upright as if worn by an invisible hero, in a front three-quarter view." if kind not in ("sword_long", "sword_great", "sword_twin",
            "staff", "bow", "wrench", "quiver") else "standing upright with the handle at the bottom.")
    add(f"gear_{kind}", group="gear", kind="gear", what=what, brief=brief + GLOWNOTE + pose, height=h, new=True,
        style_refs=GEAR_STYLE, live=[os.path.join(BL, "gear.py"), "{fbx}", kind])

# --- faction gear sets (Lemp 2026-12-07: "build a lot more gear ... for all the skins"): one set per GearLooks.Sets
# faction, 8 pieces each. Codex paints one set sheet per faction (art/tripo/sets/<Set>/sheet.png), each piece is cut
# from it as that piece's painting (hero.png), then Tripo models it and gear_finish.py makes it game-ready ---
SETS = [  # (Id, Finish from GearLooks, motif, helm kind, armour kind)
    ("Suncrest", "sunlit brass and ivory", "sun discs, sunburst rays and warm golden light; brass with ivory "
     "enamel", "crown", "chestplate"),
    ("Cinderforge", "ember orange and hammered copper", "glowing embers, forge sparks and hammered copper plates with "
     "dark iron rivets", "helm", "chestplate"),
    ("Brambleguard", "moss green and aged brass", "thorny bramble vines, oak leaves and moss on aged brass", "hood",
     "tunic"),
    ("Rimewarden", "ice blue and silver", "frost crystals, icicles and snowflake engravings on bright silver", "crown",
     "mail"),
    ("Riftkeeper", "amethyst and pale iron", "amethyst crystals and glowing arcane runes set in pale iron", "helm",
     "chestplate"),
    ("Hearthwatch", "brick red and worn bronze", "hearth flames, brick-red cloth and sturdy worn bronze like a town "
     "guard", "helm", "mail"),
    ("Lanternwood", "honey amber and dark oak", "small amber lanterns, lantern glass and carved dark oak", "hood",
     "tunic"),
    ("Moonstone", "pearl white and slate blue", "crescent moons, pearly moonstones and slate-blue enamel", "crown",
     "mail"),
]
SET_PIECES = ["sword_long", "sword_great", "sword_twin", "staff", "bow", "wrench"]
GEAR_H = {"sword_long": 4.6, "sword_great": 6.6, "sword_twin": 3.4, "staff": 6.2, "bow": 4.6, "wrench": 3.4,
          "helm": 1.8, "hood": 1.5, "crown": 0.75, "chestplate": 2.1, "tunic": 2.1, "mail": 2.3, "bracer": 0.8, "greave": 1.0, "cuisse": 0.9,
          "boot": 0.8, "amulet": 0.45}
for name, finish, motif, helm, armour in SETS:
    # (2026-12-14: + bracer, the set's forearm guard, art/tripo/armguards.py)
    # (2026-12-15: + greave and cuisse, the leg guards, art/tripo/legguards.py)
    # (2026-12-17: + boot and amulet, art/tripo/gear_sheets.py feet)
    for kind in SET_PIECES + [helm, armour, "bracer", "greave", "cuisse", "boot", "amulet"]:
        add(f"sets/{name}/{kind}", group="set", kind="gear", set=name, piece=kind, finish=finish, motif=motif,
            what=f"the {kind.replace('_', ' ')} of the {name} gear set ({finish}; {motif})", height=GEAR_H[kind],
            new=True)

ORDER = [k for k in ITEMS if k.startswith("tower_") and "lantern" not in k] + ["ranger_archer"] + \
    [k for k in ITEMS if "lantern" in k] + [k for k in ITEMS if k.startswith("pet_")] + \
    [k for k in ITEMS if k.startswith("gear_")] + \
    [k for k in ITEMS if ITEMS[k]["group"] == "monster"]
