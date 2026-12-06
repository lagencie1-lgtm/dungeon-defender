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

# --- pets (remakes of the batch2 paintings) ---
for pet in ("babydragon", "crystalowl", "emberfox", "glowbug", "leafling", "minigolem", "mosskitten", "phoenix",
            "slimey", "starunicorn", "stonepup", "voiddrake"):
    add(f"pet_{pet}", group="pet", kind="pet", what=f"a cute companion pet: the {pet}",
        painting=os.path.join(REF, "batch2", f"pet_{pet}.png"), height=2.5)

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
     "A chunky grey-stone gargoyle with mossy patches and cracks, stubby horns, a toothy grin, glowing amber eyes, "
     "broad stone bat wings, thick clawed hands and feet. " + WINGS, "avian", 5.0),
    ("kobold_bomber", "Kobold Bomber, a small runner that charges walls and explodes",
     "A small scrappy lizard-like kobold with orange-red scales, a big grin, a leather harness carrying a large round "
     "black bomb with a fizzing fuse strapped on its BACK (not in its hands), goggles pushed up on its head. " + POSE,
     "biped", 3.5),
    ("cliff_ogre", "Cliff Ogre, a slow heavy club-wielding giant",
     "A huge hulking ogre with grey-blue skin, a big belly, tiny head with an underbite and two tusks, a fur and "
     "leather loincloth, iron arm bands, a big wooden club hanging from its right hand down beside its leg. " + POSE,
     "biped", 9.0),
    ("thunder_roc", "Thunder Roc, the giant storm-bird boss of the Stormspire Cliffs",
     "An enormous majestic storm eagle, dark blue and white feathers, golden beak and talons, a crown of crackling "
     "purple-blue lightning feathers on its head, glowing electric-blue eyes, wing tips crackling with small "
     "lightning crystals. Imposing boss. " + WINGS, "avian", 14.0),
    ("phantom", "Phantom, an invisible ghost of the Sunken Crypt (only special towers reveal it)",
     "A floating hooded ghost with a tattered pale teal-white cloak that fades into wisps below (no legs), two glowing "
     "cyan eyes in a dark hood, small ghostly hands with long fingers held out to the sides. Spooky but not scary. "
     "Full body facing the viewer, hovering, arms slightly out to the sides.", "biped", 6.0),
    ("veil_goblin", "Veil Goblin, a cloaked goblin assassin of the Sunken Crypt that turns invisible",
     "A lean sneaky goblin with green-grey skin, a dark violet hooded cloak with a shimmering silver edge, a scarf over "
     "the mouth, sharp narrow eyes, two small curved daggers sheathed on the belt (not in hands). " + POSE,
     "biped", 4.5),
    ("wisp", "Wisp, a small invisible flying spirit of the Sunken Crypt",
     "A small floating spirit flame, a round glowing pale-cyan core with a simple cute face (two dark eyes), wrapped "
     "in swirling ghostly blue-green flame wisps and a trailing tail, a few tiny floating sparks. Full body facing the "
     "viewer, hovering.", "others", 2.5),
    ("crypt_skeleton", "Crypt Skeleton, a skeleton warrior that gets back up once",
     "A chunky cartoon skeleton warrior, ivory bones, a cracked round skull with glowing green eye sockets, a dented "
     "rusty iron helmet, a torn dark-green tabard, a small round wooden shield strapped to its back, a rusty short "
     "sword hanging from its right hand beside its leg. " + POSE, "biped", 5.0),
    ("tomb_spider", "Tomb Spider, a big spider that webs towers",
     "A big round tomb spider, eight thick stubby legs, a dark purple body with a bone-white skull-like pattern on "
     "its abdomen, a cluster of glowing green eyes, small fangs, fuzzy tufts on its legs. Standing on all eight legs "
     "facing the viewer.", "octopod", 4.5),
    ("lich", "the Lich, boss of the Sunken Crypt",
     "A tall skeletal sorcerer king, a skull with glowing teal eyes, a jagged dark-iron crown with green gems, long "
     "tattered deep-purple and black robes with gold trim, a bony hand holding a tall staff topped with a glowing "
     "green skull crystal (staff held upright at its side, not in front), a floating green spell book beside it. "
     "Imposing boss. " + POSE, "biped", 13.0),
]:
    add(id, group="monster", kind="monster", what=what, brief=brief, rig=rig, height=h, new=True,
        style_refs=MONSTER_STYLE)

ORDER = [k for k in ITEMS if k.startswith("tower_") and "lantern" not in k] + ["ranger_archer"] + \
    [k for k in ITEMS if "lantern" in k] + [k for k in ITEMS if k.startswith("pet_")] + \
    [k for k in ITEMS if ITEMS[k]["group"] == "monster"]
