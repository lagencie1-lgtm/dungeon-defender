# Tripo batch (Lemp 2026-12-06)

Lemp: "make all the bad models in tripo ... choose the best model option for the roblox game", "use codex also in
the workflow", plus new monsters for maps 4 and 5 (flyers, invisible ones) and a detector tower (Hex Lantern).
Nothing here is in the game yet: no Roblox upload, no publish.

## Per model (`art/tripo/pipeline.py`, list in `items.py`)

1. **Codex paints** (`gpt-6.2-astra`, fallback `gpt-6-astra`; the log says which):
   new models first get a hero painting from a written brief with existing paintings as style references
   (`pipeline.py hero <id>`), then every model gets ONE 2x2 sheet front/right/back/left
   (`pipeline.py views <id>`), cropped to `view_*.png` (1024 px).
2. **Tripo** (tripo MCP, Studio credits): upload the four views, `multiview_to_model`, then download the GLB
   (`<label>_tripo.glb`, meshopt-compressed). Ids are in each folder's `log.md`.
3. **Measure** (`pipeline.py post <id> <glb> <label>`): Blender turns the GLB into the kit form (`game/<label>.fbx`,
   one mesh, base centred, scaled to the game height, texture shrunk to `game/<label>_paint_1024.png` for Roblox),
   phone stand-ins at 120 and 360 px from the run camera (`<label>_phone*.png`), 16-frame turntables painted and grey,
   `<label>_compare.png` (painting | live | Tripo, views below), then the **blind Codex judge 3 times**
   (vs the live model with a coin flip where one exists, else scored alone against the painting from 16 sides).
   Result: `<label>_result.json`, one line in `RESULTS.md`. A remake is kept only if it beats the live model.

## Step 0: which Tripo model (Storm Wyvern, same four views)

| | triangles | judge alone (phone / framing / shape / colour) | blind A/B, 3 runs |
|---|---|---|---|
| HD v3.1-20260211 | 19,302 | 7.0 / 6.7 / 7.0 / 6.0 | 7 / 7 / 6 / 6 |
| **HD v3.5-20261108** | 19,854 | 6.7 / 6.7 / 7.0 / 6.3 | **8 / 7 / 7 / 6** |

Both: family hd, 4 views, face_limit 20000 (Roblox takes 20,000 triangles per MeshPart; both came in under),
triangles, texture_quality detailed (4K, shrunk to 1024 for Roblox), pbr off. Both took about 90 s.
**v3.5 wins** the direct comparison (reads better at phone size, truer shape) at the same cost and size, so the batch
uses HD v3.5. Not used: Smart Mesh Nexus v2 (quads delivered as FBX, fewer faces, less detail; meant for retopology),
pbr (Roblox SurfaceAppearance would need more texture memory on phones).

## Results

`RESULTS.md`: id | label | triangles | Tripo scores | live scores | kept.

## Monster variants (Lemp 2026-12-07: "keep all 3 versions and use them in different maps")

Rigged, game-ready GLBs in `variants/`. Each variant is its own enemy. Not uploaded yet (wait for Lemp's "upload").

| file | source | colours | map |
|---|---|---|---|
| tomb_spider_crypt.glb | tomb_spider/rb_rigged.glb | slate, bone bands, teal eyes (full rebuild) | Map 5 Sunken Crypt |
| lich_crypt.glb | lich/rb_rigged.glb | black/slate robes, bone, teal light, holds the spellbook | Map 5 Sunken Crypt |
| veil_goblin_crypt.glb | veil_goblin/rb_rigged.glb | slate hood, teal edge, grey-green skin | Map 5 Sunken Crypt |
| tomb_spider_ember.glb | tomb_spider/mv35_rigged.glb | magenta/red, orange cuffs | a later warm map (Lemp: "the redish version perhaps in another map later") |
| lich_ember.glb | lich/mv35_rigged.glb | magenta robes, gold trim | a later warm map |
| veil_goblin_ember.glb | veil_goblin/mv35_rigged.glb | magenta hood, orange leather | a later warm map |
| tomb_spider_ash.glb | tomb_spider/col_rigged.glb | dark slate (retexture, flatter) | spare variant for a later map |
| lich_ash.glb | lich/col_rigged.glb | dark slate (retexture, no book) | spare variant for a later map |
| veil_goblin_ash.glb | veil_goblin/col_rigged.glb | dark slate (retexture) | spare variant for a later map |
| stone_gargoyle_storm.glb | stone_gargoyle/col_rigged.glb | grey stone, moss | Map 4 Stormspire Cliffs |
| thunder_roc_boss.glb | thunder_roc/img3_rigged.glb | armoured storm boss | Map 4 Stormspire Cliffs boss |

Blind judge totals (of 40) in each `log.md` and on `colour_round_sheet.png`: crypt 27.7 / 26.0 / 26.3, ember 27.7 / 27.3 / 26.3,
ash 27.0 / 26.6 / 23.7, gargoyle 28.4, Roc boss 28.7. The pink gargoyle (`stone_gargoyle/mv35_rigged.glb`) and the
older Roc (`thunder_roc/img2_rigged.glb`) are still in their folders if a map wants them.

## In the game (2026-12-08, Lemp: "upload")

Everything that won its blind judge went up as NEW Roblox assets (the live ids were left alone): `game_upload.py`
(models as Model assets, paints shrunk to 1024 as Decals), ids in `game_ids.json`, written into `src/shared/Art.luau`
(`game_upload.py wire`, each line notes the id it replaced). Not uploaded yet: the Hex Lantern and the new monsters
(their maps and mechanics don't exist yet), the Tripo archer (below).

- **Towers** (14 looks; Ballista 3 was already Tripo): `tower_game.py` turns each kit fbx into the game's part
  contract. Ballista 1-2: the crossbow (every loose piece above the trestle) is `Skin_barrel`. Flame 1-3: the turret,
  everything above a plane cut through the drum, is `Skin_barrel` (both cut faces capped). Frost 1-3: the crystal above
  the snow cap is `Skin_roof` (rises on each shot). Storm and Ranger: Body only. All parts wear one paint (the part
  paints point at the same id; the kit's `_gold/_props/_silver/_roof` paints left Art.luau). Each look keeps its live
  height. `TowerService` LEVEL_LOOKS: new Muzzle (the weapon's mouth, from `tower_game.py`), Mark (both mastery
  banners clear, `art/blender/mastery_clip.py`: 0 crossing triangles on all 14), Ranger Archers on the new lookout floors
  (L3's archers 2.7 tall so their hoods clear the cone roof). Preview of each split: `<tower>/game/final_preview.png`
  (git-ignored work folder).
- **Pets** (12): the kept version (img for the Star Unicorn and Void Drake, tripo for the rest). One painted Body;
  PetService scales every pet to 2.3 studs as before.
- **Gear** (16) and **faction sets** (64 pieces, `gear_<kind>_<set>`): the finished gear (`gear_finish.py`: live length,
  white glow part). `HeroService.attachGear` wears a set's own model when it has loaded (untinted, the glow part in the
  item's rarity colour, Neon), else the base model in the set's tint as before.
- **Archer**: the live one stays. The Tripo archer is one mesh, and ArcherLife draws the bow with separate Head, Body,
  ArmL, ArmR, Bow and Quiver parts; it needs a split before it can go in.
