# Tower look pipeline (spec, vetoable)

Lemp 2026-11-22: "upgrading should also upgrade the asset look ... make a pipeline with codex to get amazing upgrade
tower pictures and use blender or other tools to build until you come extremely close to the picture".

## What changes per level

Every defender has 3 levels (Config.Towers.*.Levels). Each level gets its own look; the silhouette grows first, so a
kid sees the level from across the lane on a phone. Glow only at the top level.

| Tower | Level 1 | Level 2 | Level 3 (max) | Colours |
|---|---|---|---|---|
| Ranger | a small wooden watch post on a stone footing, one archer | a round stone tower with a timber lookout and a shingled cone roof (today's model) | taller: a second stone storey, brass-banded, green banners, two archers, a glowing green gem on the finial | wood brown, warm stone, forest green |
| Flame Cannon | a squat iron mortar on a stone ring | a bigger bronze cannon with a coal hopper | twin barrels on a turning brass turret, glowing vents | iron, bronze, fire orange |
| Frost Crystal | one ice shard on a frosted stone | a crystal cluster with a silver ring | a tall crown of crystals around a floating core that glows | pale stone, ice blue, silver |
| Storm Obelisk | a short rune stone | a carved obelisk with a copper rod | a tall obelisk with a floating storm orb and copper coils | slate, copper, storm violet |
| Ballista | a light wooden bow on a stand | a heavier ballista with iron arms | a double ballista on a stone bastion with a crank and banners | oak, iron, crimson |
| Oak Barricade (on the path, 2026-11-24) | three oak logs between sharpened posts, rope lashing | four logs, iron-banded posts, a round shield crest | branch: Thornwall (stakes pointing out at the enemies, braces behind) or Rootwall (roots over the wall and the road, moss, a sapling) | oak, rope, iron, red-brown tips / moss green |

The Oak Barricade stands across the path instead of on a plinth: `art/blender/tower_barricade_detail.py -- out.fbx
<l1|l2|thorn|root>`, sheet `python art/make_tower_sheets.py barricade` (four looks, cut into
`art/ref3d/tower_barricade_<l1|l2|thorn|root>.png`). Its plan view stays centred on the wall line (the game centres
the model's box on the path).

Rules: same footprint at every level (it stands on the same plinth and keeps its spot), height grows about 15% per
level, the turning head and the muzzle stay separate nodes on the game's pivots, feet on the ground (test/ground).

### What the player sees change in the shot (2026-11-24, research brief: "each level looks different and fights visibly differently")

Where a level adds a visible weapon, the shot comes from it. Damage per second stays exactly as it was: the damage of
one shot is split across the visible weapons (src/server/TowerService.luau `shoot`). Nothing is rebalanced.

| Tower | Level 1 | Level 2 | Level 3 |
|---|---|---|---|
| Ranger | one archer draws and looses an arrow | one archer, the same | both archers draw and loose, an arrow each, 0.12 s apart, half the damage each |
| Flame Cannon | the mortar kicks and lobs a fire shell | the bronze cannon, the same shot | the two barrels fire in turn, half a cooldown apart, half the damage each; each blast still sets goblins burning |
| Frost Crystal | a frost ring spreads from the tower and slows | the same ring, more slow | the same ring; the orb glows (no separate shot) |
| Storm Obelisk | lightning leaps from the rune | from the rod's tip | from the orb between the horns, then goblin to goblin |
| Ballista | one bolt | one heavier bolt | the two ballistae loose a bolt each, a quarter second apart, half the damage each |

Each level's muzzles come from the builders' MUZZLE lines (`LEVEL_LOOKS[...].Muzzles` for the two-weapon levels).

### Visible while art loads, and on low effects (2026-11-24)

- **Preload:** as the models load on the server, ArtService writes each tower look's mesh and texture ids to
  `ReplicatedStorage.TowerAssets`; `src/client/TowerStandIn.client.luau` fetches them all (ContentProvider:PreloadAsync)
  as a run starts loading.
- **Stand-in:** every placed tower carries a `StandIn` model (TowerService `setStandIn`): a body, a top and a weapon
  block in the tower's own colours, its footprint and its look's height. Each client shows it until that look's meshes
  and textures are fetched, then hides it (no pop: same footprint and height). Upgrades set a new one for the new look.
  It gives way 0.8 s after the meshes are in even if a texture is still on its way, and 1.5 s after the look appears
  at the latest (the film caught it standing beside a freshly uploaded ballista whose paint was still processing).
- **Measured in the film** (Studio on Lemp's PC; its asset cache is warm, a phone's first run will be slower):
  stand-in drawn 0.05-0.10 s after the tap, swapped for the real look 0.37-0.65 s after it (gates 0.3 s and 1 s).
- **Low effects:** a LocalScript may not set Roblox's graphics level ("lacking capability RobloxScript"), so the
  film's low-effects pictures are an approximation: shadows and every post effect (bloom, sun rays, colour grading,
  depth of field) turned off on that client. Materials and draw distance, which graphics level 1 also lowers, cannot be
  changed from a script.

## The pipeline, per tower (Blender from code, no Tripo; Lemp 2026-11-23)

Lemp 2026-11-23: "you make a better workflow to make something amazing ... without the need of Tripo". Hub buildings
stay the Tripo models they are; every tower is built in Blender from code.

1. **Target pictures (Codex).** One image with the three levels side by side, same three-quarter view from slightly
   above, white background, the game's painted style (art/STYLE.md). Cut into `art/ref3d/tower_<kind>_l1..l3.png`
   (`art/make_tower_sheets.py`). Lemp makes the taste call on the sheet before anything is built.
2. **Part list from the picture.** Every part the picture shows, with its size measured off the picture (studs, the
   picture's height = the level's height): written as the size table `DEFAULTS` at the top of the builder
   (`art/blender/tower_<kind>_detail.py`) and checked by eye against the picture part by part.
3. **Real detail in the model** (`art/blender/tower_kit.py`): separate cut stones in offset rows on a tapering wall, a
   bell roof of overlapping shingles in tiers, lattice balconies with corbels and riveted brass plates, arched doors
   with voussoirs, banners with sag and emblems, ivy vines with heart leaves, swags, brass bands, ribs, crowns, the
   archer as built pieces. So light and occlusion already read like the picture before paint.
4. **Shape loop** (`scripts/tower_fit.py <kind> <level>`): builds the outline only, renders it at the picture's angle
   and tries every size a few percent bigger and smaller, keeping what overlaps the picture better (with rules such as
   "a wall never widens toward the top"), with smaller steps each round. Results: `art/blender/params/*.json`.
5. **Paint from our own views** (`scripts/tower_paint.py model.fbx picture.png`): the model is baked with the kit's
   painted textures and occlusion, rendered from four sides (`art/blender/tower_project.py views`: the picture's own
   angle plus three sides 90 degrees apart), Codex repaints that sheet in the look of the picture keeping every outline,
   and the paint is projected back onto the model (each texel from the view that sees it best). A separately painted
   picture never lines up with a model; a repaint of the model's own render does. The plain bake stays as
   `<model>_base.png`.
6. **Measured match, every round logged** (`scripts/tower_round.py <kind> <level> <round> model.fbx "what changed"`):
   `reviews/towers/<kind>_l<level>/round_XX.png` (picture | model | outline diff, four sides, the numbers),
   `round_XX_flicker.gif` (picture and model flipping in one frame) and `rounds.md`.
   Gates (`scripts/match_score.py`): outline IoU >= 90%; region colour (mean CIE Lab per cell of a 6 x 12 grid) <= 10,
   calibrated on the picture itself (`scripts/match_calibrate.py`: the picture 6% lighter or darker and softened scores
   3-6); detail (edge density inside the outline) 0.85-1.3 of the picture's; every part of the part list present; a
   blind Gemini comparison of 8 or more. At least 8 rounds per level.
7. **In game:** each level has its own model (`tower_<kind>_l1..l3`, `LEVEL_LOOKS` in TowerService with height and
   muzzle); upgrading swaps the look with a short spring settle and a small dust ring. The upgrade panel shows the
   next level's picture. Triangles about 8-12k per level (one Body MeshPart plus glowing c_ parts).
8. **Judged** on the phone view in a real run (film rig, Gemini) and by Lemp.

Pilot: the Ranger, all three levels, end to end, before the other four.

### Pose against the object's layout (coordinator 2026-11-24, Ballista round 4)

A pose fitted to one painting angle must also satisfy the object's physical layout, named per weapon type and checked
by a gate in the builder; the outline search may change only what the layout leaves free (yaw, size, pitch within
the weapon's range), never the layout itself. Round 3 rolled the Ballista's bow upright to match the painting's C
shape: from that one angle it fitted, from every other side it read as a hoop.

| Weapon | Layout the gate checks |
|---|---|
| Ballista | bow arms within 15 degrees of the stock's top plane, left and right mirror images (tips' offset < 0.02), span 0.8-1.0 of the stock, string from both tips to the notch, bolt on the stock (`LAYOUT` in `tower_ballista_detail.py`, the build stops on a fail) |
| Flame Cannon | barrel bore along the barrel's axis, twin barrels mirror images |
| Storm Obelisk | obelisk upright (axis within 5 degrees of vertical), rings level |
| Frost Crystal | crystals grow upward from the base, none below the plinth's top |

The weapon's own colours come from the painting's weapon region (gate: `scripts/weapon_colour.py`, median dE <= 10);
the painter repaints only what the painting doesn't show, so the weapon atlas keeps its painting-measured colours.

### Fits the phone screen; no towering level 3 (coordinator 2026-11-26)

Two rules in `scripts/tower_rules.py`, from the film's phone view at the run camera (`Config.RunCamera`, 32 degrees,
20.5 studs, aim 3 up), with the tower placed at the film's spot:
- **Fits the screen:** the top of the tower's outline (roof tip, finial, flag) is at least 5 % of the screen's height
  below the top edge. Measured before the fix: the other towers 16.8-43.4 %; the Ranger's levels 2 and 3 touched the
  edge (0.4 %, roof cut off).
- **No towering level 3:** no tower's level 3 is more than 1.3 times as tall as the tallest other tower's level 3
  (heights from `LEVEL_LOOKS` in TowerService). Before: Ranger 19.64 studs, 1.64 times the Storm Obelisk's 11.96.
At this camera about 4.25 % of the screen's height per stud of tower height near the top (from the Frost and Storm
levels), so a tower near the film's spot needs to stay under about 14.8 studs. The Ranger's level 2 went from 15.63
to about 14.4 studs and level 3 from 19.64 to about 14.6 (walls lower, roofs flatter, the level 3 tower narrower by
0.78 so its proportions still match the painting: outline 71.7 -> 86.8 %), the archers moved down with the balcony.

### No face read (coordinator 2026-11-26)

Kit-built towers don't turn in the game (no turners), so the pose built in Blender is what players see. A barrel's
mouth seen from the run camera is an ellipse whose short-to-long ratio is |cos| of the angle between the barrel and
the view. Two or more bore openings of one level above 0.8 (nearly face-on circles side by side) read as a face with
goggles, and `scripts/tower_rules.py` fails them. The Flame Cannon builder writes each bore's axis and mouth to
`art/models/tower_flame_l<n>_bores.json`; the rule reads those with the film's camera (horizontal 0.6, 0, 0.8 and
`Config.RunCamera`'s pitch). Before: the Flame Cannon's level 3 at 0.91 and 0.91; after (barrels turned to the right
and raised 32 degrees): 0.61 and 0.61. `scripts/tower_rules.py` also reports each level's gold share (vivid gold-hued
pixels of its outline in the phone view), measured, not a gate. `scripts/level_overlap.py` estimates the film's
level overlaps offline from fast builds (it reads a few points higher than the film).

## Tools

Everything above runs on what is on this PC: Blender 5.2 (bevel, lathe, bmesh, Cycles bake), Python with Pillow and
numpy, Codex image generation (Lemp's ChatGPT login), Gemini for blind judging (free key). Nothing to install.

| Tool | What it would add | Cost |
|---|---|---|
| Roblox SurfaceAppearance (PBR maps) | real roughness and normal detail on stone and metal | free; one more texture set per model (memory on phones), must be judged on a phone |
| An image upscaler (e.g. Real-ESRGAN) | sharper 2048 paint from the 1024 painted sheets | free; needs Lemp's OK to install |
| Tripo image-to-3D | used for towers again: Ballista level 3 test 2026-12-01, then Lemp 2026-12-06 "make all the bad models in tripo" (art/tripo/README.md) | - |
## Painterly paint, shared with pets (Lemp 2026-11-23: "use the painterly workflow from the pets thread")
What makes the pets look painterly (read from scripts/pet_paint.py and art/blender/pet_project.py; we call them, we
never copy or edit them):
- **Views.** `pet_project.py views` renders the model's own plain bake straight from four sides (front, its left,
  back, its right) into one 2 x 2 sheet, orthographic, 512 px per view, white ground. Not 16 views and no top view.
- **Painter.** Codex image generation repaints that sheet with the target painting as the second picture: "soft
  painterly strokes, rich warm shading, small painted details, clean dark-brown outline", every view kept in place,
  size, pose and outline. `--noface`: the painter gets the model with eyes and mouth already filled with the skin
  round them (`no_face`, a diffusion inpaint of the `_keep.png` marks) and is told to paint none, so it never draws a
  second face. One painting job at a time.
- **Bad views.** `align` stretches each painted view's outline box onto the rendered one and measures the overlap;
  a view under 62 % is not projected (`skip=`), so paint never lands on the wrong parts.
- **Brush tone.** `--crisp N` (optional) median-filters the painter's small strokes into clean patches, doubles and
  sharpens the sheet. Without it the strokes stay as painted.
- **Seams between views.** Each texel takes its colour from the views that see it (depth test, facing > 0.3),
  weighted by facing^8, the front view x6: one side wins clearly (no ghost faces from blending two paintings). The
  painter's dark outline round each view is cut off (7 px rim refilled from inside) before projecting.
- **Gaps.** Texels no view paints well get `painter_tone`: the plain bake shifted by a small 3D colour table learnt
  from where the paint did land (a colour grade), so they match instead of showing flat patches.
- **The base is protected.** The plain bake is copied once to `<name>_base.png` and never overwritten; the painted
  result goes to the texture the game loads. Eyes and mouth (`_keep.png`) come back untouched from the base.
- **Measure.** `pet_match.py` "detail": mean edge strength (FIND_EDGES) inside the outline at 256 px, as a percent of
  the target picture's (Baby Dragon gen2 last: 71 %).

For the archer (several parts, one picture each): `scripts/archer_paint.py` packs Head, Body and both arms into one
temporary mesh with one atlas (`art/blender/archer_project.py pack`), runs the pets' views, painter (our own
humanoid wording of the no-face prompt), `align` and `project` on it unchanged, then cuts the atlas back into the
parts' own pictures. The bow and quiver are not sent to the painter and keep their paint. The face keeps the front
painting only: eyes, brows and mouth are the `_keep.png` marks.

**Towers: tried and stopped (coordinator 2026-11-24, round C).** The pets' pass lost to the towers' current paint on
every level tried, on colour dE against the level's painting and on the detail measure:

| Level | colour dE before -> after | detail ratio before -> after |
|---|---|---|
| Ranger 1 | 9.6 -> 15.9 | 1.07 -> 0.78 |
| Ranger 2 | 10.5 -> 13.1 | 1.05 -> 0.94 |
| Ranger 3 | 9.1 -> 12.8 | 0.98 -> 0.80 |
| Flame Cannon 1 | 14.7 -> 17.3 | 1.27 -> 0.88 |
| Flame Cannon 2 | 15.6 -> 16.9 | 1.23 -> 0.88 |

Why: four views see too little of a tower straight on. Only 20 to 37 % of the surface got direct paint; the rest got
the painter's tone (a colour grade of the old paint), which flattens it. Twelve views (8 round, 4 from above,
`art/blender/project12.py`, `scripts/tower_painterly12.py`, checked with the renders themselves as the painting) still
see only 13 % of Flame Cannon level 2's atlas within the facing needed: much of a tower's surface is under roofs,
between parts and inside. Towers keep their paint; the pass stays a pet and archer tool. Results:
`reviews/towers/painterly/`.

## Tower mastery banners (2026-11-30)

The Veteran and Champion marks (Config.TowerMastery, PR #10) are one small prop each, made with this pipeline:
- **Target pictures:** `python scripts/mastery_art.py target veteran|champion` (Codex; the champion is painted from the
  veteran's picture so both are one banner). `art/ref3d/mastery_<tier>.png`.
- **Builder:** `art/blender/mastery_banner.py` (tower kit: hand-cut timber, folded cloth on a grid, the veteran's torn
  foot measured off its picture, holes, tear and patch; the champion's swallowtail, gold trim, finial and tassels).
- **Shape loop:** `python scripts/mastery_fit.py <tier>` (sizes and the painting's camera, with a layout gate).
- **Paint:** `PROP_AZ0=-58 python scripts/prop_paint.py mastery_<tier> all` (the four views turned so they look at the
  thin cloth 45 degrees off its faces), then `python scripts/mastery_grade.py <tier>` (grade by material: cloth, wood,
  gold, cream, iron; a banner's pole and cloth share every height band, so the towers' height-band grade does not fit).
- **Rounds:** `python scripts/mastery_round.py <tier> <n> art/models/mastery_<tier>.fbx "what changed"` ->
  `reviews/mastery/<tier>/`. Ratings: `python scripts/mastery_rate.py` (Astra, per part).
- **Where it stands:** the corner of the 5 x 5 plinth is inside every look's footing (measured: 277-977 crossing
  triangles per look at 4.2 studs). Each level look has its own spot (`Mark` in LEVEL_LOOKS), found by
  `art/blender/mastery_clip.py` (slides the banner out along its direction, plants it on the footing or the ground, the
  first spot where nothing above the spike crosses the look wins, for both banners). Rule: 0 crossing triangles above
  the foot for every look and both banners (`reviews/mastery/clip_<tier>.json`). Height 3.4 studs (at 4.2 most looks'
  roofs and crystals reach over the spot).
- **Studio check without upload:** `test/mastery.project.json` builds each banner locally as an EditableMesh from
  `test/mastery/BannerMesh_<tier>.luau` (`art/blender/mastery_dump.py`) and runs the real placement code on every
  tower, level and tier (`scripts/studio_test.ps1 -Project test/mastery.project.json -Tag MASTERY`).
- **Phone view:** `art/blender/mastery_phone.py` (the run camera, a phone-shaped frame, a level 1 Ranger).

## Picture check of defenders in the game (2026-12-19)

Lemp 2026-12-19: graphical checks run on Codex `gpt-6.3-astra`, every other Codex job on `gpt-6.2-sol`
(`JUDGE_MODEL` and `MODELS` in `art/tripo/pipeline.py`).

- **Frames:** `python scripts/device_pass.py --loadout iphone_se` builds each of the nine loadout defenders and five
  older ones (Ranger, Flame Cannon, Frost Crystal, Storm Obelisk, Ballista) alone, at level 1 and level 3, opens its
  panel and takes a phone frame with a fixed camera: 26 studs away like the hero's camera, on the defender's front,
  from the first direction with a free view (the log says `shot camera <step> free view`).
- **Judge:** `python scripts/defender_frame_judge.py` shows Astra each frame beside the defender's icon, 3 runs, and
  scores reads / icon / world / panel from 1 to 10. Results in `reviews/defender_frames/` (scores.json, judge.md).
  The older defenders are the bar: compare means, not single frames (one frame moves about 1 point between runs).
- **Rule:** the new defenders' mean total is within 2 points of the older ones' (of 40). First run: new 19.5, older
  22.3. After making the new ones up to 30% bigger, a thin range ring in place of the pale disc and less glow on the
  Sun Prism: new 21.1, older 22.9 (`reviews/defender_frames/before-after.jpg`).
- **Still open, model work:** Astra names the same things on most level 3 looks: they read orange and gold in the
  game's warm light, and the part that says what the defender is stays small (Gale Totem's face and wind curls,
  Hornet Hive's hornets, Guard Post's roof and shield, Thorn Sower's scoop, Venom Bloom's spitting mouth).

### Remake of the five weakest looks (2026-12-19, Lemp "go remake the 5")

Guard Post 3, Gale Totem 1 and 3, Hornet Hive 3 and Thorn Sower 3 were painted again from new designs (`REMAKES` in
`art/tripo/items.py`): fewer, bigger parts in the colours of the defender's button icon, which is the last style
picture of the painting (`art/tripo/<id>/icon_ref.png`). Tripo multiview v3.5 on account 2, one try each, Astra
model judge keep=True for all five. In the game on the phone the five went from a mean of 18.2 to 22.5 of 40, all
nine new defenders from 21.1 to 22.3 against 22.9 for the older ones (`reviews/defender_frames/remake-before-after.jpg`).
Hornet Hive 3 stands 9.4 studs tall, not 10.4: the new look is 7.1 wide at 8 studs and has to stay inside 8.4.
A remake uploads as new assets: take the look's entry out of `art/tripo/game_ids.json` first (`upload` skips names it
already knows), the old ids stay in Art.luau's "(was ...)" notes.
The shot camera of the device pass now also wants 12 free studs in front of the lens and logs its direction: one
pass had put a house roof over the left third of the frame.

### Colour pass on the paint: tried, no gain (2026-12-20, Lemp "Go")

Astra's most repeated note on the models was "gold reads as dull orange clay, the timber has no dark shadows".
`art/tripo/paint_grade.py` regrades a look's paint by hue (wood less saturated and darker, gold lighter and yellower,
green and turquoise fuller). On the grey model renders the 27 looks of the nine new defenders looked clearly better.
In the game on the phone they did not: levels 1 and 3 scored 21.9 of 40 with the graded paint against 22.3 before,
while the five older defenders, untouched, moved from 22.9 to 22.7. So the old paint stays in the game
(`reviews/defender_frames/scores-colour-pass.json` holds the graded run, the 27 graded decals are uploaded but not
wired). What this says: on the Forest map the game's warm light decides how orange a defender reads, not its paint.
A new design moves the score (the five remakes: 18.2 to 22.5), a colour grade of the same design does not.

### Level 2 looks in a run (2026-12-20)

The device pass now pictures every defender at level 1, 2 and 3, and the judge takes `--levels 2`. Two things made
pictures of the same defender differ between passes, both fixed in `test/devices/Devices.server.luau`:
the route built the next defender before the one before it was gone, so it could land a ring further out (it now
waits until the building ground is empty and logs `built <type> <n> studs from the picture spot`); and the camera
took its height from the hero, who stood on a ledge 5 studs up in every second pass (the camera's floor is now the
defender's own Base, the hero stands at a fixed place beside the defender, and the log line names eye, defender and
hero spots). Compare scores only between passes whose log shows the same eye.
Judge a saved set of frames beside a running pass with `FRAMES_DIR` and `SCORES_FILE`.

Base line with the live paint, all 42 frames from one pass with the steady camera (eye (-15, 18, -28),
`reviews/defender_frames/scores.json`): new 21.5 of 40, older 21.5. Level 1: 21.9 and 22.4, level 2: 20.3 and
20.8, level 3: 22.1 and 21.3. Lowest new looks: Guard Post 2 (17.7), Thorn Sower 2 (18.7), War Drum 2 (19.0),
Hornet Hive 2 (19.3), Boulder Catapult 2 (19.6), Guard Post 1 (19.7). Lowest older ones: Storm Obelisk 1 (16.0),
Ballista 3 (17.6), Storm Obelisk 2 (18.0). The pass before it (camera 2 studs higher, hero elsewhere) gave level 2
new 20.1, older 21.8: single numbers move about a point between passes, the order at the bottom does not.
Guard Post, Hornet Hive, Thorn Sower and Gale Totem mix the old design (levels 1 and 2; Gale Totem only level 2)
with the remade level 3 (`reviews/defender_frames/levels-1-2-3.jpg`, scores of the pass before).

### Remake of seven looks, so each defender is one design (2026-12-20, Lemp "Yes remake them go")

Guard Post 1 and 2, Hornet Hive 1 and 2, Thorn Sower 1 and 2 and Gale Totem 2 got new designs that are smaller,
simpler forms of the remade level 3 (`REMAKES` in `art/tripo/items.py`). `REMAKE_FAMILY` gives a remake below
level 3 the remade level 3 `hero.png` as a style picture before its icon, so shapes, colours and materials carry
over. Paintings and view sheets by gpt-6.2-sol, Tripo multiview v3.5 from the front and back views on account 2:
all seven worked at the first try. Model judge (gpt-6.3-astra): keep=True for all seven.
Heights and Marks stay (every new reach + 1.1 is inside the Mark the look had; widest is Hornet Hive 2 at 7.8
studs). New Muzzles for Thorn Sower 1 and 2 (the raised scoop) and Hornet Hive 1 and 2 (the big hive's entrance,
found with `tools/front_bulge.py`-style front vertices and `tools/band_centroid.py`).

In the game on the phone (one pass, steady camera, eye (-15, 18, -28); before = the base line above):
the seven went from 20.1 to 21.7 of 40, the five untouched looks of the same four defenders from 22.6 to 22.3.
Guard Post 2 17.7 to 22.7, Hornet Hive 2 19.3 to 21.6, Thorn Sower 2 18.7 to 21.0, Thorn Sower 1 21.0 to 22.4,
Guard Post 1 19.7 to 20.6, Hornet Hive 1 22.7 to 23.1, Gale Totem 2 21.3 to 20.3 (inside the one point a frame
moves between passes). All frames now: new 21.8, older 21.5; level 2 new 21.2, older 20.8.
`reviews/defender_frames/scores.json` holds the base line with these twelve frames replaced;
`reviews/defender_frames/remake7-before-after.jpg` shows the seven before and after.
Astra's most repeated note on the new frames is size: the defender is small beside the hero on a phone, so the
shield, the hornets and the scoop stay hard to see.

### Blind check of the painting before Tripo (2026-12-20, Lemp "check the picture with blind Astra before")

`python art/tripo/hero_blind.py <old folder> <id..>`: gpt-6.3-astra sees the old and the new painting of a look as
A and B in a random order (large, plus a 96 px phone thumbnail), is not told what the defender is nor which is new,
names what it sees, scores read, silhouette, colour and style (40 in all) and picks one. 3 runs, order drawn again
each run. A painting passes when it wins at least 2 of 3 and its guesses name the defender's job. Run it BEFORE
the views sheet and Tripo; a painting that fails is repainted with the judge's notes in its brief.
For the seven looks above Lemp's message arrived after Tripo had built them, so the check ran afterwards:
six new paintings won 3 of 3 (tower_guard_l1 34.3 against 26.6; tower_hive_l1 32.0 against 29.0; tower_hive_l2 31.3 against 27.7; tower_sower_l1 35.0 against 28.0; tower_sower_l2 34.0 against 29.0; tower_gale_l2 34.0 against 24.0) and every guess named the right job.
Guard Post 2 was a draw (new 31 against old 29, 4 wins in 9 runs; notes: closed door and broad roof read as a
village cottage, the thin spear rack vanishes at phone size). A second design was painted (open arched lookout,
narrower roof, two tall spears at the front corners, flag with a gap above the roof): 4 of 4 against the old
painting (32.5 to 24.0) and 4 of 4 against the first remake (32.0 to 26.2). Tripo built it (one more model on
account 2), model judge 31.4 of 40 (first remake 28.9), keep=True.
In the game on the phone the second design lost: 20.0, 18.3 and 18.7 of 40 in three scorings, against 22.7, 22.0
and 22.0 for the first remake (Guard Post 1 and 3 in the same frames stayed level, 20.4 and 22.6). It is narrower
(4.4 studs against 6.5 at the same height), so it is smaller on screen, and the wide red roof was what read at
phone size. The first remake stays in the game; the second is in `tools/remake7-guard2-v2/` (Roblox model
129348423564350, paint 96391869199015, not wired).
Lesson: the blind painting check sorts out a painting that reads as the wrong thing, but a painting that wins it
can still lose in the game. The phone frame check stays the last word, and screen size (width at the game height)
counts for as much as the design.
