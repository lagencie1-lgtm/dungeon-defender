# Beautiful battle maps (started 2026-12-08)

Lemp, 2026-12-08: "next look at the maps itself we need the maps to be visually beautiful. Use tripo to create map
models if you can not make it with code to a high rating".

## How it is measured
- Stills: `python scripts/map_tour.py <take>` (Studio, iPhone 13 landscape, the real run camera). Five per map:
  spawn view (`hero`), first lane view (`lane1`, by the enemy gate), overview, mid-fight (`lane4`, a frozen wave and
  defenders), portal approach (`lane7`).
- Judge: `python scripts/map_beauty.py judge <take>`: blind Codex gpt-6.2-sol (medium), told nothing about the maps'
  history, 8 aspects 1-10, mean of 2 runs. **The weakest aspect is the grade.** Log: `scores.md`.
- Target: `python scripts/map_beauty.py paint <take>`: Codex paints the beautiful version over the spawn and overview
  stills (same camera and layout, the lane readable). `target-<Map>-<view>.jpg`, side by side in
  `now-vs-target-<Map>.jpg`.

## Baseline (take beauty0, live v79 line)

| Map | ground | landmarks | edges | foliage/props | light | colour | phone readability | overall | grade |
|---|---|---|---|---|---|---|---|---|---|
| Cursed Forest | 4.0 | 5.5 | **2.0** | 4.5 | 3.5 | 4.0 | 4.0 | 4.0 | **2** |
| Magma Fortress | 4.0 | 3.5 | **2.0** | 3.0 | 3.5 | 4.0 | 3.5 | 3.0 | **2** |
| Crystal Caves | 4.0 | 5.0 | **3.0** | 4.0 | 3.5 | 4.5 | 4.0 | 4.0 | **3** |

Both runs agreed within 1 point on every aspect. Edges are the weakest on all three maps. The overview is taken with
the haze switched off, so it shows the world's edge more harshly than a player sees it. It is still the same view in
every round.

## What the targets have that the maps lack (target vs now, my read + the judge's flaws)

| | Cursed Forest | Magma Fortress | Crystal Caves |
|---|---|---|---|
| Edges / backdrop | rolling wooded hills and a far treeline instead of a bare green slope to the sky | a crater rim of basalt cliffs, the fortress wall with banners and chains along the top, lava falls | a real enclosing cave: stepped rock walls, ribs, mine-timber tunnel mouths (now: black void) |
| Ground | one matte earth road with worn stones and soft mossy shoulders; warm flagstones | lighter ash-grey paving on courts and road, lava with rock banks | pale warm stone floor (now: navy, reads as a hole), rocky banks on the canals |
| Set pieces | gravestones and an iron fence at the chapel, the keep with ivy and an old tree, giant mushrooms | forge with a glowing mouth, heavy gate towers, braziers on plinths | timber hoist, mine supports, rails and carts full of crystals, lanterns |
| Foliage / props | characterful oaks with gnarled trunks, mossy rock clusters | burnt trees cut back to a few groves, basalt spires instead | big crystal clusters massed at the wall feet, stalagmites |
| Light | golden afternoon, violet shade, depth haze | warm lava bounce, violet sky, haze | cool cave light, amber lantern pools along the road |

## Planned models (to confirm with Lemp before spending credits in bulk)

Rule: code/Blender only where it can reach 9; Tripo (account 1, HD v3.5 multiview, 1024 texture, about 8-15k
triangles each) for organic, detailed pieces. Every model: Codex paints 4 views, 16-frame turntable, blind judge
against the old piece; only winners stay.

| Map | Piece | How | Why |
|---|---|---|---|
| all | backdrop rings (hills / crater rim / cave walls) | code (terrain + Blender ridge meshes) | huge, simple shapes; must match the terrain and the outline |
| all | road and ground repaint, lighting and colour grade per map, sky | code (TexturePack, Lighting) | biggest gain for no credits |
| Forest | mossy rock cluster (2 variants) | Tripo | organic, our rocks read as plastic |
| Forest | gravestone group with a small iron fence | Tripo | crafted detail code cannot paint |
| Forest | giant mushroom cluster | Tripo | replaces the small mushroom props |
| Forest | forest lantern post (replaces the thin lamp posts) | Tripo | |
| Magma | basalt spire cluster (2 variants) | Tripo | replaces most burnt trees |
| Magma | forge with a glowing mouth | Tripo | the map's landmark |
| Magma | fortress wall section with banner and chains (backdrop) | Tripo | repeats along the crater rim |
| Magma | brazier on a stone plinth (replaces lamp posts) | Tripo | |
| Caves | big crystal cluster (2 variants) | Tripo | the existing code crystals score low |
| Caves | stalagmite cluster | Tripo | |
| Caves | mine timber support / tunnel mouth | Tripo | |
| Caves | miner's lantern on a post (replaces lamp posts) | Tripo | |

About 16 Tripo models. Nothing is uploaded to Roblox before Lemp's go-ahead; uploads are always new asset ids.

## Round 2 (2026-12-09, Lemp: "upload go")

- **Uploaded** the 10 judged winners as NEW Roblox assets, model + paint each (20 assets, `art/tripo_maps/upload.py`,
  ids in `art/tripo_maps/map_ids.json`, wired into `Art.luau`). No live id was patched.
- **Placed**: spires (Magma rise), braziers, cave and forest lanterns, cave crystals, forest mushrooms through the
  swap table; the **forge** takes the furnace kit piece's place in the furnace court (the slag run now starts at its
  mouth, z -41), the **fortress wall** takes the two curtain-wall kit pieces at the south gate (`KIT_SWAPS` in
  MapBuilder: the kit's solids and build blockers stay). New tour views `forge`, `gatewest`, `gateeast`.
- **Skies fixed**: `PreloadAsync` answers Failure on the client for every image id string, also for model paints
  that show fine (measured with a paint probe), and MapSky refused the sky on that. It now sets the sky anyway; the
  tour reads "MapSky loaded" on all three maps (before: default sky on all three).
- **Blind judge, take beauty3** (Codex gpt-6.2-sol medium, 2 runs): grade Forest 3 (was 2), Magma 3 (was 2),
  Caves 3 (was 3). Edges rose on all three (Forest 2 -> 3, Magma 2 -> 3, Caves 3 -> 3.5); weakest is now edges on
  the Forest and readability (lane vs ground, bright props vs enemies) on Magma and the Caves. See scores.md.
- **Second Tripo try** (account 1, crisper view paintings: broad clean planes, notched masses) for forest rocks,
  cave stalagmites, gravestones: all three lose again (5.0-7.0 phone, paint 4.7-5.3); Tripo rounds the spires and
  softens the planes whatever the painting. Not uploaded. Next for edges: code (rock ridges, far walls) rather than
  a third Tripo try.
- Checks: map tour PASS 0 failures; autotest wins (portal 100), no script errors; the gamepad "Readable" check
  fails on 8 px captions and the ground test misses 4 barricade plinths on the portal ramps: both fail the same
  way on the commit before this round (measured), so they are not from it.

## Round 3 (2026-12-09, code only, no uploads)

| Take | What changed | Forest | Magma | Caves |
|---|---|---|---|---|
| beauty3 | round 2 (models, skies) | 3 (edges 3) | 3 (readability 3, edges 3) | 3 (readability 3, edges 3.5) |
| beauty4 / 4b | road lifted per map (`GroundLooks.ThemeLift`), kerb = the floor's own material on Magma and the Caves, a far third ridge round Forest and Magma, a cave-wall backdrop round the Caves, lighter cave walls | 3 (edges 3) | **3.5** (edges 4, readability 3.5) | 3 (edges **4**, readability 3) |
| beauty4c | Magma road as the pale paving, more and bigger far trees on the Forest hills | 2 (edges 2) | 3 (readability 3) | - |

beauty4c was no better, so it was taken back; the code is the beauty4/4b state (tour beauty4d: PASS, skies on all maps).
Edges rose to 4 on Magma and the Caves. What holds the grade now: readability on Magma and the Caves (the judge:
"monsters and defenders blend into the clutter", the lane hard to follow at bends) and the Forest overview's bare
outer slopes. Next: fewer, quieter props along the lane bends and a darker floor beside the lane; a forest that
continues over the far ridge (a painted far-wood skirt instead of more tree models).

Barricades: an on-path defender has no plinth, so on the steep ramps up to a portal rise its low end floated up to 2
studs (test/ground, 4 misses, also on the commit before round 2). Now a spot whose road varies more than 0.35 studs
under the footprint is refused with "Too steep here", and the invisible base reaches the road. test/ground: PASS,
0 of 5705. Autotest: all three maps won, portal 100. Still failing, from before: the gamepad "Readable" check (8 px
captions).

## Round 4 (2026-12-09, code only, no uploads)

Step back, stills next to the target paintings (`now-vs-target-*.jpg`). The gaps the judge keeps naming, biggest first:
1. **Value and colour grade.** The targets are bright, warm and clear with one value step between road, floor and
   walls; the maps are murky (dark brown Magma, navy Caves) and had no colour grade at all.
2. **The ground paintings themselves.** The road painting (`t_cobble`) is dark brown on every map, so no tint can make
   it lighter than the floor: a tint only darkens a painting. On Magma the pale basalt paving of the courts and wall
   rims "makes a stronger turn than the lane"; in the Caves "the brown lane blends into the floor". Targets: a light,
   cool ash road on Magma, a mid-value clay road in the Caves, calm low-detail floors.
3. **Edges.** Scenery reads as an island in the overview: the Forest's outer slopes are bare, the Caves' and Magma's
   rims are an even ring of the same crystals/spires.

Done here: a colour grade per battle map (`MapGrade` ColorCorrection: a little brightness, contrast and saturation,
a warm tint; Magma and Caves exposure up), kept at about half of what first looked right. The Forest's outer hills
in a dark canopy material. Take beauty5: Forest 3, Magma 3.5, Caves 3 (grades held; Forest ground and foliage, Magma
landmarks and Caves ground each rose half a point). Tried and dropped: a darker cave floor beside the road (beauty5b,
colour fell).

Needs new paintings (uploads, Lemp's go): gap 2 can only close with new ground paintings as baked TexturePacks:
a light cool ash cobble road for Magma, a mid-value clay road for the Caves, and a calmer forest-floor dirt for the
Forest road (3 terrain TexturePacks, each colour + normal + roughness). A far-forest canopy painting would close the
Forest's edge for good.

Tests on the final code: map tour PASS, autotest won all three maps (portal 100), ground test PASS 0 of 5705.

## Round 5 (2026-12-09/10, Lemp: "roads and forest go")

- **Painted** (Codex gpt-6.2-sol medium, `scripts/ground_paint.py`): `t_road_ash` (Magma, a light cool ash stone road),
  `t_road_clay` (Caves, a warm mid-value clay road with flat stones), `t_road_forest` (Forest, calm packed earth) and
  `t_far_canopy` (tree crowns from above, for the Forest's outer hills). Each with a normal map (height from the
  painting's brightness) and a roughness map; forest and clay roads blended to tile without a seam.
- **Uploaded** as 12 NEW image ids (`scripts/ground_upload.py`, ids in `art/textures/ground_ids.json`). Open Cloud
  answers with Decal ids; the images inside were read in a play test (`test/decal.project.json`).
- **Phone packs baked**: Studio bakes and uploads a TexturePack by itself when it opens a place holding a variant
  without one; its auto-recovery copy holds the ids, read with `rojo syncback` (`scripts/ground_bake.py`). No Studio
  publish. `check-terrain-packs.ps1`: verified 20 of 20 terrain materials.
- **Wired**: road = Cobblestone on all three maps, now `t_road_forest` / `t_road_ash` / `t_road_clay`; LeafyGrass =
  `t_far_canopy` on the Forest, whose first hill row is now canopy too (6b).
- Filming needs Studio in front: with another window in front the whole take froze on one frame. `map_tour.py --front`
  raises Studio, used only when the PC has been idle for 4+ minutes.

| Take | Forest | Magma | Caves |
|---|---|---|---|
| beauty5 (round 4) | 3 (edges 3) | 3.5 (readability 3.5) | 3 (readability 3) |
| beauty6 (new roads, canopy) | 3 (edges 3) | 3 (edges 3; readability **4.5**, colour 5) | **3.5** (readability 3.5, light 4.5) |
| beauty6b (Forest: calmer road tint, canopy on the near hills) | **3.5** (edges 3.5; colour 3.5) | - | - |

The roads did what they were for: Magma's lane readability 3.5 -> 4.5 and the judge now asks only to "keep the pale
cobble centre"; the Caves' road is "a continuous band" in the overview. Magma's grade fell on edges (4 -> 3) with no
edge change: judge spread. What holds the grades now: edges (Magma's crater rim "a stack of red rock rings", the
Forest's even treeline), colour on the Forest (lime foliage vs orange masonry vs violet), and on the Caves the cyan
channels and purple dividers cutting the road, and the grey spawn floor.
Tests: map tour PASS (beauty6, beauty6b), autotest done without script errors, ground test PASS 0 of 5706.

## Round 6 (2026-12-10, code only; the three options in order, each judged blind, kept only when better)

| Take | What changed | Forest | Magma | Caves |
|---|---|---|---|---|
| beauty6/6b | round 5 (roads, canopy) | 3.5 | 3 | 3.5 |
| beauty7 | edges: every rim row staggered (a shoulder hill at another height beside each hill); Magma's two near rows open a 34-degree gap where the run camera looks, onto the far wall with a lava fall; Magma's rise faces in ash, not red (the "rippled red stripes") | 3.5 (edges 4) | 3 | **4** |
| beauty8 | Magma's ash rock to charcoal (`GroundLooks.ThemeTint`); Forest grass less lime, more haze; Caves darker canals and a warmer floor | 3.5 | 3 (colour 5, readability 5) | 3.5 -> Caves part dropped |
| beauty8c | low shelves (Magma) and copses (Forest) on the rise itself | 3.5 | 3 | 4 | dropped: no gain
| beauty9 | the kept code, judged once more | 3 | 3 | 3.5 |

Kept: staggered rims and Magma's gap and lava fall, ash rise faces, charcoal rock, the Forest's calmer grass and haze.
The same code scored half a point apart between takes (beauty8 vs beauty9), so round 6 moved the grades by about
the judge's spread: Magma's colour and readability hold at 5 / 4.5-5 and its landmarks rose to 5; the grade is held
by edges on all three maps. The overview shows a small field inside a broad bare rise on every map; tints and
terrain balls do not fill it (beauty8c). It needs set pieces on the rise (wall runs, towers, ruins, cave timbers)
or a lower overview camera.
Tests on the final code: map tour PASS (beauty9), autotest done without script errors, ground test PASS 0 of 5706.

## Round 7 (2026-12-10, code only: set pieces on the rise, existing kit and uploaded models, no new uploads)

On each map's rise, one spot per bearing step (Magma 14, Caves 10, Forest 8; Magma's rim gap left open), the first
tread 18-40 studs past the outline, turned to the field: Magma a `map_magma_wall` run between two
`mapkit_pillar_magma` towers, the Caves `mapkit_arch_crystal`, `map_cave_crystals_b`, `mapkit_pillar_crystal`, the
Forest `keep_field_ruin`, `mapkit_tower_forest`, `mapkit_arch_forest`. Scenery only (no collision, fades over the hero).

| Take | What | Forest | Magma | Caves |
|---|---|---|---|---|
| beauty9 | round 6 final | 3 | 3 | 3.5 (edges 3.5) |
| beauty10 | set pieces (search bug: only 1 / 6 / 2 placed) | 3.5 | 3 | 3.5 |
| beauty10b | 7 / 24 / 10 placed | **3.5** | 3 (readability 5, ground 4.5) | 3.5 (edges **4**) |
| beauty10c | Magma's walls and towers about twice as big | - | 3 (readability 4) | - | dropped

Kept beauty10b. Gains are within the judge's spread (half a point); none of the aspects fell. Magma's edges stay at 3
whatever stands on the rise: the judge now names "a near-continuous ring of similar red crystals and dark rock", i.e.
the massed spires on the rise and the rim, not the bare slope.
Tests: map tour PASS (beauty10b), autotest done without script errors, ground test PASS 0 of 5705.

Round 7b (2026-12-10): Magma's rim spires thinned to fewer groups with wide gaps (15 instead of about 40 on the rise),
take beauty11: Magma 3 (edges 3, ground 4 vs 4.5): no better, dropped. The judge's complaint moved from the
spire ring to "no clear cliff silhouette or distant architecture": Magma's edges need a silhouette (a new landmark
model or a much taller cliff wall), not less clutter.

Round 8a (2026-12-10): Magma's far wall much taller (crowns 170-230 studs, staggered), take beauty12: Magma 3
(edges 3, same total as beauty10b): no better, dropped. The judge: "no clear foreground, middle distance or far
silhouette". Next: one painted landmark model per map on the horizon (art/tripo_maps: magma_volcano, forest_keep,
cave_geode; paintings and views made, Tripo jobs waiting for Lemp's go).

## Round 8b: Tripo landmarks (2026-12-10)

Lemp: "landmarks go". tripo2 had no credits (insufficient_balance), so the three jobs ran on Tripo account 1
(multiview v3.5, hd, 12k faces). Turntables: `art/tripo_maps/<id>/mv35_turntable16_paint.png`.

| Landmark | Tris | phone | shape | paint | fit | keep (mean >= 7) |
|---|---|---|---|---|---|---|
| magma_volcano (volcano with a keep and lava falls) | 11868 | 7.0 | 6.0 | 6.0 | 7.0 | no (6.5) |
| cave_geode (crystal arch) | 11648 | 6.3 | 6.0 | 6.0 | 7.0 | no (6.3) |
| forest_keep (ruined keep in oaks) | 11932 | 5.3 | 4.3 | 5.0 | 5.7 | no (5.1) |

Mock placement (`scripts/landmark_mock.py`, take mock13): each render composited at the map rim in the spawn view
and the overview, then the blind map judge. Result vs beauty10b: Forest 3.5 -> 3.5, Magma 3 -> 3, Caves 3.5 -> 3.5;
the landmarks aspect did not move (5 / 4.5 / 5). Reason: the game cameras look down at the lanes and never see the
horizon, so a backdrop landmark sits in a corner under the HUD. Not uploaded, not in the game.
Sheet: `mock13-landmarks-placed.jpg`.

## Round 9: the rim and slopes the battle camera sees (2026-12-10)

Landmarks left out (round 8b). Grades are the weakest aspect, mean of 2 blind runs; baseline beauty10b:
Forest 3.5, Magma 3, Caves 3.5.

| Take | Change | Forest | Magma | Caves | Kept |
|---|---|---|---|---|---|
| beauty13 | worn road shoulders (noisy voxel band of a second floor material beside the kerb) | 3 | 3 | (refused: Slate is Ground.Rough, build test failed) | no: they hardly show at 4-stud voxels |
| beauty14 | Forest far wood spread evenly (the old loop hit its cap in grid order, one side stayed bare); Caves clustered crystals + dark smooth shoulders | 3 (edges 3.5) | 3 | 3 (edges 3, readability 4.5) | far wood yes (a fix, edges unchanged); crystals no (barer slopes, a giant crystal over the lane view) |
| beauty15 | Caves shoulders only | | | 3 (edges 3, readability 4) | no |

Nothing in this round moved a grade past the judge's noise (about ±0.5). The edges aspect still sets the grade
on all three maps. `shoulders()` stays in TerrainBuilder, unused, for a later try with a finer surface (decals or
a ground mesh, not 4-stud voxels).

## Benchmark: top Roblox tower defence maps, same blind judge (2026-12-10)

What does our 3-3.5 mean? The same Codex judge (gpt-6.2-sol medium, same prompt and aspects, 2 runs) scored public
gameplay frames of popular Roblox TDs next to our maps, all shuffled, every set told only "a view of the battle map
during play", all frames cut to 480 px wide (the YouTube frames' size; ours were scaled down to match).
Frames: YouTube's own auto frames (hq1-hq3) of public gameplay videos; the wiki images are behind a bot check and
the games' store pictures are promo renders. The frames are kept outside the repo (not ours to commit).

| Set (frames) | ground | landmarks | edges | foliage | light | colour | readability | overall | grade |
|---|---|---|---|---|---|---|---|---|---|
| OURS Crystal Caves (3) | 4.0 | 4.0 | 4.5 | 4.5 | 4.0 | 5.0 | 3.5 | 4.0 | **3.5** |
| OURS Magma Fortress (3) | 5.0 | 4.0 | 3.0 | 4.0 | 4.0 | 5.0 | 4.5 | 4.0 | **3.0** |
| OURS Cursed Forest (3) | 4.5 | 5.5 | 4.0 | 5.0 | 4.0 | 4.0 | 3.0 | 4.0 | **3.0** |
| Tower Defense Simulator, story cave (3) | 4.0 | 5.5 | 3.0 | 4.0 | 4.0 | 4.0 | 3.0 | 4.0 | **3.0** |
| Tower Defense Simulator, city on a phone (3) | 4.0 | 4.0 | 3.0 | 4.0 | 4.0 | 4.0 | 3.5 | 4.0 | **3.0** |
| Tower Defense Simulator, Ruby Escort (3) | 4.0 | 3.5 | 3.5 | 4.0 | 3.5 | 3.0 | 3.0 | 4.0 | **3.0** |
| Anime Defenders (3) | 4.0 | 4.5 | 4.0 | 5.5 | 4.0 | 3.5 | 3.0 | 4.0 | **3.0** |
| Toilet Tower Defense (2) | 4.0 | 4.5 | 3.5 | 2.5 | 3.0 | 3.5 | 5.0 | 3.5 | **2.5** |
| Tower Defense X (3) | 3.0 | 2.0 | 3.0 | 3.0 | 3.0 | 3.5 | 4.0 | 3.0 | **2.0** |

What it means:
- This judge is harsh: the most played Roblox TDs grade 2-3 and never pass 5.5 on any aspect. Our maps are level
  with them or a half point above (ground and colour are our strongest; no set beats our 5.0 colour).
- So a 9 from this judge is not "the best Roblox TD", it is the judge's own bar: "a shipped, loved, hand-crafted
  game world" (Kingdom Rush, Dungeon Defenders). Going by the fixes the judge gives every set, a 9 has: a layered
  backdrop (two or more walls, ledges or tree lines, fading into haze) that continues past the field on every side;
  a lane with one continuous mid value and painted, worn shoulders sunk into the ground; set pieces with their own
  silhouette; props grouped with a reason; and combat that never hides the units (short, small effects).
- The aspects that keep everyone low are the same for all: edges (3-4.5) and readability (3-3.5 when effects
  or scenery crowd the lane). Readability under combat effects is where the others lose most; edges is where we do.
- Caveat: 2-3 low-res frames per game, mid-fight, from other players' videos; one judge. Good for calibration, not
  a ranking.

## Plan: rim pieces as models, code first (next round)

The battle camera sees the rise right behind the lanes (out 3-40 studs) and, in the overview, the rim all round.
Two or three new pieces per map, built in `art/blender/map_kit.py` like the existing kit (one painted style, phone
sized, about 1-3k triangles each), placed on the rise treads by the round 7 set-piece code (MapBuilder), each judged
alone (`maps.py` judge_alone, keep at mean >= 7) and then in the game (keep only if the map's grade rises):

| Map | Piece | What it is | Why (judge) |
|---|---|---|---|
| Magma | `cliff` | a basalt cliff block 24 long, 14-20 high, stepped ledges, two thin lava seams, flat top for a pillar | "build two layers of broad basalt cliffs around the basin" |
| Magma | `lavafall` | a shorter cliff with one lava fall down its face into a small pool (paint, no particles) | "carry the visible lava channels into the cliffs" |
| Magma | `rampart` | a fortress wall corner 16 long with a squat tower stub and a banner, on the crater rim | "the fortress looks like a playset dropped into a crater" |
| Forest | `outcrop` | a mossy rock outcrop 16 across with roots over it and ferns at its foot | "a broad, nearly featureless green apron" |
| Forest | `fallen_tree` | a fallen hollow giant trunk 20 long with a root plate, moss and mushrooms | groups with a reason, low silhouette under the canopy |
| Forest | `ruin_long` | a long overgrown ruin wall with two arched windows, 18 long, 8 high | distant architecture between the groves |
| Caves | `shelf` | tiered rock shelves 20 across, three steps, crystal veins in the faces | "root them in tiered rock shelves, farthest receding into haze" |
| Caves | `stalagmites` | a group of three stalagmites 10-18 high | breaks the regular ring of crystal bouquets |
| Caves | `scaffold` | a timber mine walkway on posts along the cave wall with a lantern and a rail end | landmark the camera sees from the lanes |

Order: Magma `cliff` and Forest `outcrop` first (the two maps graded 3), one film per piece pair. Tripo only with
Lemp's typed go.

## Round 10: rim pieces in code, judged alone (2026-12-10)

`art/blender/map_kit.py` pieces `cliff` (magma) and `outcrop` (forest), judged by `art/tripo_maps/rim_judge.py`
(blind Codex, 3 runs, picture 1 = the map's target painting; keep at a mean of 7 over phone/shape/paint/fit):

| Piece | Try | Tris | phone | shape | paint | fit | mean |
|---|---|---|---|---|---|---|---|
| cliff | v1 even grid of thin columns, basalt texture | 3852 | 4.7 | 5.0 | 3.7 | 4.0 | 4.4 |
| cliff | v2 three masses, talus, lava fissures | 7992 | 5.3 | 5.0 | 4.0 | 5.0 | 4.8 |
| cliff | v3 broad columns in terraces, flat plum paint, lava cracks (kept in the kit) | 4684 | 6.0 | 5.0 | 4.0 | 4.7 | 4.9 |
| outcrop | v1 rounded boulders, moss rock texture, root, bushes (kept in the kit) | 2860 | 5.0 | 5.0 | 4.0 | 5.0 | 4.75 |
| outcrop | v2 angular rocks in flat planes, fern fans | 1384 | 5.0 | 4.0 | 3.7 | 4.0 | 4.2 |

None reaches 7: built from boxes, cones and spheres with tiling paint, the judge keeps reading "a bundle of posts",
"cobblestone wallpaper", and paint stays at 4. For comparison the Tripo landmarks (round 8b) reached 6.3-6.5 alone.
Not uploaded, not in the game.

## Round 11: rim pieces from Tripo, judged alone (2026-12-10, Lemp: "tripo edges go")

Same two pieces as round 10, made the Tripo way: Codex gpt-6.2-sol (medium) hero painting and 4-view sheet, Tripo
HD v3.5 multiview, 12k face limit, standard texture. tripo2 refused (insufficient_balance), so both jobs ran on
Tripo account 1 (two HD jobs, about 90 credits). Judged by the same blind judge alone (`maps.py post`, 3 runs,
picture 1 = the piece's own painting; keep at a mean of 7). Sheet: `art/tripo_maps/rim_tripo_sheet.jpg`
(painting, phone view, 16 sides).

| Piece | Try | Tris | phone | shape | paint | fit | mean |
|---|---|---|---|---|---|---|---|
| magma_cliff | mv35 (Tripo as delivered) | 11742 | 7.0 | 6.0 | 5.0 | 6.0 | 6.0 |
| magma_cliff | mv35g (+ plum contrast grade of the paint, `regrade.py`) | 11742 | 7.0 | 6.0 | 5.0 | 6.0 | 6.0 |
| forest_outcrop | mv35 (Tripo put its front at 180 deg, so the phone view showed the plain back) | 11836 | 5.0 | 5.3 | 5.7 | 6.0 | 5.5 |
| forest_outcrop | mv35b (turned to face front, TRIPO_TURN=90) | 11836 | 7.0 | 5.7 | 5.7 | 6.3 | 6.2 |
| forest_outcrop | mv35bg (+ olive contrast grade) | 11836 | 7.7 | 5.3 | 6.0 | 6.0 | 6.25 |

- Tripo lifts both pieces about 1.2-1.5 points over the code versions (4.9 and 4.75) and lands where the Tripo
  landmarks did (6.3-6.5). None reaches 7. A paint grade alone changes nothing past the judge's noise.
- What the judge still marks down: from the sides and back the cliff reads as "a regular staircase" and "a broad
  slab", the outcrop as "two upright boulders with a level moss rim"; the paint is "waxy, soft gradients", the
  cliff's lava "rusty grooves". The fronts (what the battle camera sees on the rise) read well (phone 7-7.7).
- Not uploaded, not in the game.

## Round 12: the Tripo rim pieces in the game (2026-12-10, Lemp: "upload go")

Uploaded below the keep bar on Lemp's go, as NEW assets (`art/tripo_maps/upload.py`, `FORCED`; ids in
`map_ids.json`): `map_forest_outcrop` mv35bg (model 78956992131738, paint 87683460151259) and `map_magma_cliff`
mv35g (model 80402609847839, paint 98321220187839). Placed by the round 7 set-piece code on the rise treads, front to
the field, scenery only (no collision, Tall: fades over the hero). The map tour now logs the Tall pieces by name, so
a take proves the new pieces loaded (Forest: 4 outcrops; Magma: 5 cliffs).

Blind judge, 2 runs per take, against beauty14 (the code before this round):

| Take | Change | Forest | Magma | Kept |
|---|---|---|---|---|
| beauty14 | before | 3 (edges 3.5, light 3, colour 3) | 3 (edges 3) | |
| beauty17 | 4 outcrops (9 studs) in the Forest's rotation (10 spots); 5 cliffs (16 studs) on Magma (15 spots) | **3.5-4** (4 runs: 4, 4, 3, 3; edges 3.75, light 4, colour 4, landmarks 5.5) | 3 (edges 3, readability 5) | Forest yes |
| beauty17b | Magma cliffs at 26 studs | | 3 (edges 3) | no |

- Forest: the grade rose about half a point and nothing fell; within the judge's noise, but the first take since
  round 7 where it went up. Kept. Sheet: `round12-forest-before-after.jpg` (left beauty14, right beauty17).
- Magma: the cliffs show in the overview but the judge still reads "broad dark rock and red patches flatten the
  rim" at both sizes. Taken out of the code and of Art.luau; the asset stays uploaded, unused.
- Tests on the final code: map tour PASS (beauty17c, 0 failures), autotest no script errors (Forest portal 100),
  the gamepad "Readable" 8 px captions fail as before (not from this round), ground test PASS 0 of 5707.
