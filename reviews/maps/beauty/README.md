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
