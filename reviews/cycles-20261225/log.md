# 20 cycles through all assets (2026-12-25)

Lemp: "20 cycles through all assets, perfect them check every inch of the asset fix everything that is not where it should be ... if its
slighty skew .. not in the hands ... not on the head ... not at the shoulder .. not on the feet ... at the end of the cycles show me what
you did and i will except the new or old one if it didnt get better". Without new Tripo models: Blender and painted textures only.

Every cycle went over all pieces with one question. Old models and paints stay in the game's asset list; nothing went live.

| Cycle | Question asked of every piece | What was found and changed |
|---|---|---|
| 1 | What does it look like today, from all sides? | 682 pictures of all live pieces (take v106), the measure every later cycle was held against |
| 2 | Is it turned or skewed? | the sets' armour was modelled a few degrees round and tilted: chest pieces, tunics, mail, helmets, hoods, crowns, arm guards turned straight (art/blender) |
| 3 | Do stones, buckles and signs sit in their settings? | gems that floated in front of the armour or sank into it seated again |
| 4 | Is it on the head? | helmets, hoods, crowns and the wizard hat centred and sized by their inside, not by their outer box |
| 5 | Is it on the shoulder? | all 16 pads built new as caps with plates round the shoulder; inside clean, top closed |
| 6 | Are the arms covered, without two boxes in each other? | own sleeves for all eight sets, arm guards end at the wrist |
| 7 | Does the amulet hang? | cord found with rays on every chest piece, pendant leans on the chest |
| 8 | Is the weapon in the hand? | 45 weapons moved along their grip so that the hand holds the middle |
| 9 | Knees and shins? | thigh and shin guards end at the joint and no longer cut through each other |
| 10 | Is it on the feet? | low boots under the shin guards, soles on the ground |
| 11 | Dark spots, white spots? | dark vertex colours removed, a matte surface instead of the shiny one that laid white spots over the paint |
| 12 | Pets | eight pets repainted or cleaned |
| 13 | Map, Outpost, Plaza | about 40 pieces repainted; a stone that hung in the air, a stone across a doorway, flames beside a furnace, a twisted trunk and a clumsy oak fixed |
| 14 | Bows, swords, staffs | one string per bow, glow fills the grooves, staff stones seated |
| 15 | One metal per set | one silver for Moonstone, Riftkeeper and Rimewarden armour and weapons |
| 16 | Monsters, bosses, guard | cleaner paint, one shield for the guard |
| 17 | Icons | 56 icons in one size, nine unit icons painted new, the rarity banner no longer covers the tower |
| 18 | Defenders and their skins | about 60 repainted, every level in the colours of its family; floating spikes and loose bits removed; barricade skins and the level 1 Venom Bloom face the right way |
| 19 | The running game: phone view, five body shapes | see below |
| 20 | Blind judge, old against new | see below |

## Cycle 19: the running game

- All new models, paints and icons were uploaded beside the live ones (art/cycles/ids.json) and wired on this branch only
  (`scripts/cycle_upload.py wire`). The live game was not touched.
- Every uploaded piece was photographed once more through the game's own loader (take c07). That found one thing no local
  picture could show: the new forge stood there white, because its part was not called "Body" and so got no paint.
  `scripts/turned_check.py` now also reports pieces that lost their colour.
- Armour on five body shapes (own, big head, long hair, bald, broad): all checks pass for all eight sets
- A whole run with the new pieces: `scripts/autotest.sh` ran to its end without a failed step
  (912 lines of report, 0 failed, the controller test included). Two of its steps were adapted to the new pieces: the amulet
  now hangs on a cord of short rods instead of two straps, and the barricade step holds three weaker goblins.

## Cycle 20: the blind judge

A picture judge got every pair, old and new, in random order without knowing which is which (`reviews/cycles-20261225/judge.py`).
Two rounds, the order swapped in the second. Result:
**307 pieces, grade 6.3 before and 7.8 after; the judge took the new one 258 times and the old one 13 times, the rest were a tie or one round each.**
No card on the choice page has a lower grade for new than for old, and all eight armour sets on the hero won both rounds.

What it found and what was done about it:

- the string of the Moonstone bow had been cut off: the live model is back, in the new silver
- loose slivers beside the stones of four amulets: removed
- dark holes between the shingles of the forge: closed
- every ring of the forest pillar had another colour: evened out (`scripts/even_pieces.py`)
- the dead tree had a dark patch, its normals still pointed inwards: fresh normals (`art/blender/lit_faces.py`), and the old bark kept
- the small lightning signs of the level 2 lantern were smeared: the clean strokes of the old paint in the new colours (`scripts/regrade.py`)
- two gears lay on each other on the back banner of the scrap ranger tower: taken away (`scripts/paint_box.py`)
- stones looked flat white in the photos because the photo rig did not colour them as the game does: rig corrected, weapons judged again
- in the game those stones were white light and hid their own shape: now cut stones in the colour of the set
  (`GearLooks.StoneMaterial`); only blades, bow strings, lantern windows, a flame and a fire ball still shine
- the ball on the Hearthwatch staff was smooth: cut like the others (`art/blender/cut_stone.py`), and as a ball of fire it still shines
- the Hearthwatch mail had lost the flame on its medallion, the Rimewarden mail the stone in its medallion: both back
- the level 2 scrap ranger tower lost clearly (smeared shingles and plates): the old paint itself in the new colours, no stroke painted anew (`scripts/recolour.py`)
