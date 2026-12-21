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
# (2026-12-19, the Astra picture check in the game: these five looks scored lowest, 16 to 19 of 40 against 22.9 for
# the older defenders. They had drifted from their button icon: orange and gold all over, and the part that says what
# the defender is too small. Remade from these designs, with the icon as the last reference picture.)
REMAKES = {
    "tower_gale_l1": "a stout carved totem pole of DARK chocolate-brown wood with ONE oversized friendly wind-spirit "
        "face filling most of it: big puffed CREAM-WHITE cheeks, cream curled eyebrows and moustache, closed smiling "
        "eyes, a round blowing mouth, and two big pointed carved ears like little wings. Two thick solid TURQUOISE "
        "wind curls, carved like chunky ribbons, wrap tightly round the pole and end in a big spiral at the mouth "
        "(solid and attached to the pole, not floating). Brass bands with rivets, a chunky brass weather vane with an "
        "arrow on top, on a low round fieldstone footing",
    "tower_gale_l3": "a tall grand totem of DARK chocolate-brown wood: on top ONE oversized wind-spirit head, wider "
        "than the pole, with big puffed CREAM-WHITE cheeks, cream curled eyebrows and moustache, a round blowing "
        "mouth and two big carved wooden wings spread at its sides; below it two smaller carved cream-cheeked wind "
        "faces. One very thick solid TURQUOISE wind ribbon spirals round the whole pole from the footing to the big "
        "mouth and ends in a large curl (solid and attached, not floating). Brass bands, a big brass wind wheel on "
        "top, two short teal cloth streamers, on a round cut-stone dais",
    "tower_hive_l3": "a hornet hive tower: a sturdy DARK-wood gallows frame of a thick post and two crossbeams with "
        "brass caps and rope windings, on a round cut-stone dais. From it hangs ONE oversized round papery hive, "
        "striped CREAM and honey gold, with a big dark round entrance hole, clearly the biggest shape of the whole "
        "tower; two smaller cream-and-gold hives hang beside and below it. Three big chunky hornets with bold BLACK "
        "and YELLOW stripes and pale wings sit on the hives (attached to them, as large as a hive's entrance hole). "
        "A few golden honeycomb plates on the post; only a very small shingled cap on the post's top",
    "tower_sower_l3": "a thorn thrower: a wide stout DARK-wood barrel hopper with broad brass bands on a round "
        "cut-stone footing, wrapped in a few thick green thorn vines. Out of its top rises ONE huge wooden throwing "
        "arm, raised diagonally high above the barrel, ending in an oversized round wooden scoop heaped with big "
        "BRIGHT leaf-green spiky bramble balls; one smaller second arm with a scoop of bramble balls on the other "
        "side, and three big bright green spiky bramble balls lying at the barrel's foot. Simple clean shapes, no "
        "gears, the big raised scoop is the first thing you see",
    "tower_guard_l3": "a tall wooden guardhouse, the big grown-up version of a sentry box: a DARK timber frame with "
        "cream plank walls and cross-braces on a low cut-stone base, an open lookout window, and a big steep peaked "
        "roof of bright RED shingles with a large waving RED flag on a pole at its tip. On the front wall hangs ONE "
        "very large round shield, red and white quarters with a brass boss and brass rim; a rack with three tall "
        "spears and two smaller round red-and-white shields stands beside the door. A small brass bell under the "
        "eaves. No stone tower, no battlements: the red roof, the flag and the big shield are what you see first",
    # (2026-12-20, Lemp "Yes remake them go": the level 2 check in the game found Guard Post, Hornet Hive, Thorn Sower
    # and Gale Totem with the old design at levels 1 and 2 beside the remade level 3. These seven are the smaller,
    # simpler forms of the remade level 3; they see its painting, so the three read as one defender growing.)
    "tower_guard_l1": "a small wooden sentry box, the little version of a guardhouse: a DARK timber frame with cream "
        "plank walls on a low fieldstone base, an open front, and a steep peaked roof of bright RED shingles with a "
        "small RED pennant on a pole at its tip. On its front hangs ONE big round shield, red and white quarters "
        "with a brass boss and brass rim; two spears lean in a small rack beside it. No stone tower: the red roof "
        "and the big shield are what you see first",
    # (tower_guard_l2, 2026-12-20: a second design (open arched lookout, narrow roof, two tall corner spears) won the
    # blind painting check 4 of 4 against this one, but in the game on the phone its model scored 19.0 of 40 against
    # 22.2 for this hut: the wide red roof is what reads at phone size. Keep the wide roof in a later repaint.)
    "tower_guard_l2": "a wooden guard hut, bigger than a sentry box and smaller than a guardhouse: a DARK timber "
        "frame with cream plank walls and cross-braces on a cut-stone base, one small lookout window, a steep peaked "
        "roof of bright RED shingles with a RED flag on a pole at its tip, and a small brass bell under the eaves. "
        "ONE large round shield, red and white quarters with a brass boss and brass rim, hangs on the front wall; a "
        "rack with three spears and one smaller round red-and-white shield stands beside the door. No stone tower, "
        "no platform: the red roof, the flag and the big shield are what you see first",
    "tower_hive_l1": "a hornet hive on a post: a sturdy DARK-wood post with one crossbeam, a brass cap and a rope "
        "winding, on a round fieldstone footing. From the beam hangs ONE big round papery hive, striped CREAM and "
        "honey gold, with a big dark round entrance hole, clearly the biggest shape of the whole thing. One big "
        "chunky hornet with bold BLACK and YELLOW stripes and pale wings sits on the hive (attached to it, as large "
        "as the entrance hole). No roof, no second hive",
    "tower_hive_l2": "a hornet hive frame: a sturdy DARK-wood gallows of a thick post and one long crossbeam with "
        "brass caps and rope windings, on a round cut-stone footing. From it hangs ONE large round papery hive, "
        "striped CREAM and honey gold, with a big dark round entrance hole, clearly the biggest shape; one smaller "
        "cream-and-gold hive hangs beside it. Two big chunky hornets with bold BLACK and YELLOW stripes and pale "
        "wings sit on the hives (attached to them, as large as a hive's entrance hole). One golden honeycomb plate "
        "on the post; only a very small shingled cap on the post's top",
    "tower_sower_l1": "a small thorn thrower: a stout DARK-wood barrel hopper with two broad brass bands on a round "
        "fieldstone footing. Out of its top rises ONE wooden throwing arm, raised diagonally above the barrel, ending "
        "in a big round wooden scoop heaped with BRIGHT leaf-green spiky bramble balls; one bright green spiky "
        "bramble ball lies at the barrel's foot. Simple clean shapes, no gears, no vines: the raised scoop is the "
        "first thing you see",
    "tower_sower_l2": "a thorn thrower: a wide stout DARK-wood barrel hopper with broad brass bands on a round "
        "cut-stone footing, with one thick green thorn vine wound round it. Out of its top rises ONE big wooden "
        "throwing arm, raised diagonally high above the barrel, ending in a large round wooden scoop heaped with big "
        "BRIGHT leaf-green spiky bramble balls; two bright green spiky bramble balls lie at the barrel's foot. "
        "Simple clean shapes, no gears, no second arm: the big raised scoop is the first thing you see",
    "tower_gale_l2": "a carved totem pole of DARK chocolate-brown wood, taller than a one-face totem: on top ONE "
        "oversized friendly wind-spirit head, wider than the pole, with big puffed CREAM-WHITE cheeks, cream curled "
        "eyebrows and moustache, closed smiling eyes, a round blowing mouth and two big pointed carved ears like "
        "little wings; below it one smaller carved cream-cheeked wind face. One thick solid TURQUOISE wind ribbon, "
        "carved like a chunky ribbon, spirals round the pole from the footing up to the big mouth and ends in a large "
        "curl (solid and attached to the pole, not floating). Brass bands with rivets, a brass weather vane with "
        "four little wind cups on top, one short teal cloth streamer, on a round cut-stone footing",
}
# (a remake below level 3 also sees the remade level 3 painting, and Gale Totem 2 the remade level 1 too)
REMAKE_FAMILY = {"tower_guard_l1": ["tower_guard_l3"], "tower_guard_l2": ["tower_guard_l3"],
                 "tower_hive_l1": ["tower_hive_l3"], "tower_hive_l2": ["tower_hive_l3"],
                 "tower_sower_l1": ["tower_sower_l3"], "tower_sower_l2": ["tower_sower_l3"],
                 "tower_gale_l2": ["tower_gale_l1", "tower_gale_l3"]}
for kind, (what, levels) in NEW_TOWERS.items():
    for level, (design, h) in enumerate(levels, start=1):
        id = f"tower_{kind}_l{level}"
        remake = REMAKES.get(id)
        add(id, group="loadout", kind="tower", height=h, new=True,
            what=f"{what}, level {level} of 3",
            brief=(remake or design) + ". One solid building on its own footing, no people. Same hand-painted look "
            "and building materials as the game's other towers (fieldstone, dark wood, brass, cream)."
            + (" The last picture is this defender's button icon: the model must be clearly that same thing, with the "
               "icon's colours (dark wood, cream, its one accent colour), bigger and richer for a higher level. Do "
               "not paint it orange or golden all over."
               + (" The picture" + ("s" if len(REMAKE_FAMILY[id]) > 1 else "") + " before it show" + ("" if len(REMAKE_FAMILY[id]) > 1 else "s")
                  + " this same defender at " + ("level 1 and level 3" if len(REMAKE_FAMILY[id]) > 1 else "level 3")
                  + ": keep those shapes, colours and materials, so the levels read as one defender growing; this "
                  "level is " + ("between the two in size and richness." if len(REMAKE_FAMILY[id]) > 1 else
                                 "its smaller and simpler earlier form.") if id in REMAKE_FAMILY else "") if remake else
               " The last picture is this same tower at level 1: this is its upgraded form, so keep its shapes, "
               "colours and materials and make it clearly bigger and richer." if level > 1 else ""),
            # (levels 2 and 3 see the level 1 painting, so the three read as one tower growing; a remake sees its icon)
            style_refs=[os.path.join(REF, "tower_storm_l2.png"), os.path.join(REF, "tower_ranger_l2.png")]
            + ([os.path.join(ROOT, "art", "tripo", other, "hero.png") for other in REMAKE_FAMILY.get(id, [])]
               + [os.path.join(ROOT, "art", "tripo", id, "icon_ref.png")] if remake else
               [os.path.join(ROOT, "art", "tripo", f"tower_{kind}_l1", "hero.png")] if level > 1 else []))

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

# blind check of the round-1 concepts (2026-12-17): small fixes the views sheet makes (3D-safe parts)
RAID_VIEW_NOTES = {
    "raid_goblin_warlord": "- make the plume a solid sculpted crest; the war banner is a thick short standard fixed flat to his back\n",
    "raid_forge_colossus": "- no smoke: each chimney ends in a solid glowing cap; the chains are thick and fixed flat to the belt\n",
    "raid_prism_matriarch": "- the crystals of her crown are clearly CYAN-BLUE (not the purple of her stone body), so the crown reads from above\n",
    "raid_bone_tyrant": "- the rib cage is closed by an armoured chest plate; the green chains are thick and joined to his wrists\n",
}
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
     # (round 2, 2026-12-17: the floating shards would melt in 3D and the slim figure read as a smear from above)
     "A big chunky crystal golem-queen, wide and heavy like a boss, not slim: a body of dark violet stone with thick "
     "glowing pale-blue and pink crystal clusters GROWING OUT OF her shoulders and back (attached, nothing floating), a "
     "tall solid crystal crown fused to her head, a simple stylised toy-like face with big glowing pale-blue eyes, broad "
     "stone shoulders, thick arms with big crystal-tipped hands, a wide heavy flared skirt of stone and crystal reaching "
     "the ground. Mysterious, chunky, kid-friendly menace. " + POSE, "biped", 12.0),
    ("raid_tempest_wyrm", "the Tempest Wyrm, the flying raid boss of the Stormspire Cliffs",
     # (round 3, 2026-12-18: round 2 read as a friendly ICE dragon, crystals like the Matriarch's, thin wing sheets)
     "A fierce chunky STORM dragon (not ice, no crystals): a thick slate-blue armoured body with a pale belly, a horned "
     "head with a mean scowling brow and glowing electric-blue eyes, a row of THICK yellow-white lightning-bolt shaped "
     "fins down its neck, back and tail, big wings with THICK rounded edges and solid dark storm-blue membranes (no "
     "holes) with glowing yellow-white lightning lines painted on them, four clawed legs with golden talons, a thick tail "
     "ending in a solid lightning-bolt shaped fin firmly joined to it. Menacing boss, still kid-friendly. " + WINGS,
     "avian", 15.0),
    ("raid_bone_tyrant", "the Bone Tyrant, the raid boss of the Sunken Crypt",
     "A giant armoured skeleton tyrant, bigger than the Bone King: thick ivory bones, a horned skull with glowing "
     "teal-green eyes, a heavy jagged dark-iron crown, a rib cage armoured with dull gold and dark iron plates, a "
     "tattered dark teal royal cape, ghostly green chains hanging from the wrists, and in its RIGHT HAND a huge "
     "two-handed bone-and-iron greatsword held DOWN beside its leg, the tip just above the ground. " + POSE,
     "biped", 13.0),
]:
    add(id, group="monster", kind="monster", what=what, brief=brief, rig=rig, height=h, new=True,
        style_refs=MONSTER_STYLE, extra=RAID_VIEW_NOTES.get(id, ""))
add("raid_seal", group="monster", kind="prop", what="a Raid Seal, a magic rune stone the heroes break during a raid",
    brief="A waist-high standing rune stone, a rough grey-blue monolith with a rounded top, wrapped in a thin brass band, "
          "deep carved runes down its front that GLOW a clean near-white (the game tints the glow per raid), a bright "
          "glowing crack running down its middle, a few small rubble stones at its base. Chunky, readable from high "
          "above, kid-friendly. Shown on its own, standing upright.", height=4.0, new=True, style_refs=MONSTER_STYLE,
    extra="- a glowing rune and the glowing crack also show on the TOP surface (the game camera looks down)\n")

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

# --- all five boss weapons (blind check 2026-12-18: chase loot for every map; Lemp's card: "All 5 boss weapons").
# Items.WeaponTypes Model; the Swordmaster holds the model once Art.Models has its id, the plain sword of its look
# until then. Twin weapons: one blade is modelled, the hero holds two. ---
for id, what, brief, h in [
    ("gear_boss_kingscleaver", "the King's Cleaver, the Goblin King's own two-handed cleaver",
     "A huge crude goblin-king cleaver: a long grip wrapped in red cloth and rope, a pommel shaped like a small gold "
     "crown, a heavy wide chopping blade of dark iron with a squared-off notched tip, big riveted iron patches, a row "
     "of three goblin-tooth spikes along the back edge and a GLOWING crack-shaped rune near the edge.", 6.6),
    ("gear_boss_cindermaul", "the Cinder Maul, the Molten Golem's own two-handed maul",
     "A huge two-handed war maul: a long dark iron haft wrapped in scorched leather, a massive blocky head of black "
     "volcanic rock bound with hammered copper bands, GLOWING molten cracks running through the rock, and a small "
     "copper spike on top.", 6.6),
    ("gear_boss_nightglass", "one of the Nightglass Blades, the Shadow Queen's own twin daggers",
     "A short elegant curved blade of dark violet crystal glass: a slim grip wrapped in black silk, a small silver "
     "crescent-moon guard, the see-through dark crystal blade with a GLOWING thin line of light along its edge and a "
     "tiny star-shaped crystal as the pommel.", 3.4),
    ("gear_boss_stormcaller", "the Stormcaller Blade, the Storm Roc's own longsword",
     "A storm-forged longsword: dark slate-blue leather grip wound with thin brass wire, a pommel shaped like a curled "
     "roc talon holding a small storm crystal, a crossguard of two swept-back brass FEATHER WINGS, a broad steel blade "
     "with a jagged lightning-bolt shaped GLOWING inlay running down its middle and a few small cloud-white feathers "
     "tied below the guard.", 4.6),
    ("gear_boss_gravelight", "the Gravelight Greatblade, the Bone King's own two-handed greatsword",
     "A huge two-handed crypt greatsword: a long grip of dark wood bound with old ivory bone rings, a small horned skull "
     "as the pommel, a wide crossguard made of two curved RIB BONES capped in dull gold, a very wide dark-iron blade "
     "with a small iron LANTERN CAGE set into its base just above the guard holding a GLOWING flame, and a thin GLOWING "
     "line of grave runes down the blade.", 6.6),
]:
    add(id, group="gear", kind="gear", what=what, brief=brief + GLOWNOTE + "standing upright with the handle at the bottom.",
        height=h, new=True, style_refs=GEAR_STYLE)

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


# --- flat pictures painted as one sheet each (pipeline.py flat <sheet>; Lemp 2026-12-17: several pieces per Codex call)
UI_STYLE = [os.path.join(ROOT, "art", "ref3d", "boss_goblin_king.png")]
FLAT_SHEETS = {
    # the Raid of the Week (docs/raid.md): the chest reveal, the boss's shield, the two raid capes
    "raid_items": dict(refs=UI_STYLE, panels=[
        dict(name="chest_raid", brief="An open treasure chest for a raid reward, seen from the front and slightly "
             "above: dark iron-bound wood with heavy gold corners, a red banner cloth draped over its front with a gold "
             "trim, a warm golden glow and a few gold coins and gems spilling out. Centred, plain white background."),
        dict(name="raid_shield", brief="A seamless square texture of a magic shield surface: a soft honeycomb of "
             "pale glowing hexagon cells, near-white with gentle light edges on a mid-grey ground (the game tints and "
             "makes it see-through). Even all over, tiles left-right and top-bottom, no centre object."),
        dict(name="cape_raid", brief="A flat cape pattern, the cloth seen straight on filling the panel: deep "
             "crimson cloth with a broad gold border at the bottom and a gold raid crest (crossed swords over a "
             "shield) in the upper middle, soft painted folds."),
        dict(name="cape_raid_legend", brief="A flat cape pattern, the cloth seen straight on filling the panel: "
             "near-black midnight cloth with rich gold embroidery along the bottom, a glowing gold crown-and-sword "
             "crest in the upper middle, faint gold star flecks, soft painted folds."),
    ]),
    # one wide banner picture per raid for its mode card and the Raid screen (no words: the game writes the name)
    "raid_banners": dict(refs=UI_STYLE, panels=[
        dict(name="raid_banner_KingsCourt", brief="A painted scene: a goblin war camp in a dark cursed forest at dusk, "
             "tents with red goblin flags, a big horned war helm on a pole in the middle, warm torch light."),
        dict(name="raid_banner_GolemForge", brief="A painted scene: a giant black-iron forge inside a volcano, rivers "
             "of glowing orange lava, a huge anvil and hammer, sparks in the air."),
        dict(name="raid_banner_QueensHall", brief="A painted scene: a grand crystal hall in a cave, tall violet and "
             "pale blue prism crystals splitting light into soft beams, a crystal throne in the middle."),
        dict(name="raid_banner_RocsEyrie", brief="A painted scene: a stormy mountain peak with a giant nest of "
             "broken stones, dark thunder clouds, bright blue lightning in the sky."),
        dict(name="raid_banner_BoneVault", brief="A painted scene: a sunken crypt vault with cold teal-green ghost "
             "light, a big bone throne with a dark iron crown resting on it, chains and old stone pillars."),
    ]),
}
# --- the Outpost's training dummy (Lemp 2026-12-16: "next to the smithy is a weird looking thing, give it a tripo
# model"): the Training Knight (Config.Enemies.TrainingKnight) wore the Obsidian Knight tinted tan. Its own prop now:
# a practice dummy the forge's armour hangs on. Static, no rig (it never walks) ---
add("training_dummy", group="hub", kind="prop", what="the Training Knight, a wooden practice dummy in the hub "
    "beside the blacksmith's forge, which players hit to try out new weapons",
    brief="A sturdy wooden practice dummy for sword training: a thick round dark-wood post standing on a heavy "
          "cross-shaped wooden foot with iron brackets; a plump burlap sack body stuffed with straw (a few straw tufts "
          "poking out at the seams, tied with rope at the waist); two short thick wooden arm beams sticking out "
          "straight to the sides, the left one holding a small round wooden shield with a red and cream target ring "
          "painted on it; it wears a dented old iron knight's bucket helmet with a visor slit and a battered iron "
          "breastplate held by leather straps, a few hammered dents and rivets. A sack-cloth head under the helmet. "
          "Friendly and a bit comical, clearly a training dummy, not a monster: no eyes, no face, no glow. Warm "
          "browns, straw yellow, worn grey iron, a touch of red. Standing upright, facing the viewer.",
    height=6.0, new=True, style_refs=[os.path.join(REF, "goblin.png"), os.path.join(REF, "tower_ranger_l2.png")])
