# Phone-scale detail pass, 2026-11-30 (cloud round)

Brief: on the phone the towers show about 1.26x the paintings' fine contrast on 14 of 15 levels (film r2c,
`scripts/phone_measure.py`); softening the paint tied, so the plan was to cut or merge small parts. Also: the Storm
Obelisk level 1 rune as a glowing carving, and better Ballista level 3 weapons. Builds on live v70 (d271c61).

This round ran in a cloud container (Blender 5.3 as a Python module, no Studio, no Codex, no Gemini), so it uses an
offline stand-in for the phone view: `art/blender/phone_proxy.py` (the model with its kit paint, sun and sky, the run
camera's angle, the tower about 105 px tall, 4x supersampled). Numbers: `scripts/proxy_measure.py` (same sharpness
and value-range measure as `phone_measure.py`), `scripts/proxy_parts.py` (each part's share of the fine contrast,
from a build saved with `HTD_BLEND=1`), `scripts/proxy_sheet.py` (labeled painting | before | after sheet).

## What the stand-in measured (all 15 levels, kit paint, mean sharpness / value range against the paintings)

| test | sharpness | value range |
|---|---|---|
| current geometry, soft daylight | 1.03 | 1.22 |
| footing and wall stones merged (30 % fewer, tighter joints, calmer colour steps) | 1.03 | 1.25 |
| paint blurred (Gaussian 6 px on the 1024 sheets), 5 levels | 1.04 | 1.21 |
| harsh light: sun 5, sky 0.4, 5 levels | 1.19 | 1.40 |
| harsh light without shadows | 1.11 | 1.29 |
| harsh light, glossy (roughness 0.35) instead | 1.07 | 1.21 |
| harsh light, shading normals blended to a soft hull of the tower | 1.21-1.24 | 1.40 |

- The busiest parts (baseline_measure.md, busiest_parts.txt): the footing ring on every tower (12-31 % of the
  fine contrast), then brass bands, stone walls, door voussoirs, strings.
- Merging those stones did not move the number: at phone size a joint between two stones is under a pixel.
- The light did: a hard sun with weak sky and its shadows add about as much as the film's gap (1.03 -> 1.19).
  So the stand-in points at light and shadow on the towers, not at small parts. The stone merge was not kept.
- Limits: the stand-in has the kit paint, not the Codex repaint (the cloud build's UVs differ from the committed
  ones, so the committed paint can't be put on it), and Blender's light, not Roblox's. The film on the PC decides.

Next test on the PC (film r2c's spot): the same towers with `Lighting.ShadowSoftness` raised and with the Forest's
`Ambient`/`OutdoorAmbient` raised a step, measured with `scripts/phone_measure.py`; if the gap closes there, the fix
is light, not parts.

## Storm Obelisk level 1: glowing carving (`tower_storm_detail.py`, `HTD_GLOW_CARVING`, default on)

The rune read as "a floating purple sign". In the painting the rune is light coming out of a cut: pale lilac in the
middle, a violet glow on the stone round it, the cut's walls lit violet. Now:
- the channel walls a lit violet (0.46, 0.29, 0.60) instead of near-black (the dark frame round a flat violet shape
  is what read as a sign),
- a pale lavender core (0.92, 0.84, 1.0, Neon) along the middle of the bolt,
- the glow 0.05 below the face instead of 0.10 (more of it seen from the run camera),
- the rune's light baked onto the stone round the cut (`tower_kit.glow_spill`, lilac, elliptical falloff).
`HTD_GLOW_CARVING=0` builds the live version.

## Ballista level 3: weapons as painted (`tower_ballista_detail.py`, `HTD_L3_WEAPON`, default on)

Earlier tries (smoother bows, 1.2x bigger, a repaint) changed size or paint only. This one changes what the weapon
is made of, following the painting: a chunky stock (0.20 x 0.15 of its length, was 0.12 x 0.11) with one dark
groove instead of two rails and two gold bands instead of three; dark steel crescent bows with a light steel edge
instead of orange wood; big gold caps on the bow tips and a big gold nose block, no dark curls; a bigger steel
head; big gold yoke cheeks with a dark pivot pin under each stock. Layout gate passes (flat bows, mirrored,
arc depth 0.42). Full turn: ballista_l3_turntable16.png. `HTD_L3_WEAPON=0` builds the live version.

## Still to do on the PC (needs Studio, Codex and the film)

1. Build both levels, Codex repaint (tools/tower_round.sh), upload NEW asset ids (never patch live ones).
2. Film r2c's spot on the phone view, `scripts/phone_measure.py`, blind Codex before/after and Gemini check.
3. The light test above.

# PC round, 2026-11-30 (Blender 5.2, Codex, Studio film)

Both candidates built, Codex-repainted (tower_paint.py, projected back), gold smoothed, colour graded
(class_grade.py), uploaded as NEW asset ids and filmed on the phone view (film.ps1 phonehq, same rig as
reviews/towers/rules). Films: `pdbefore` (live v70 ids), `pdafter` (candidates), `pdlightb`, `pdlightc` (candidates,
lighting changed for the film only). Tower rules (yellow / face / fit) pass on pdbefore, pdafter and pdlightb.

## Fix found on the way: the rune's light shone through the slab
`tower_kit.glow_spill` measured its ellipse only across the face, so the lilac spill was baked onto the back of the
stone too (a second glowing disc, frames 6-11 of the first turntable). It now also falls off along the face's
normal (`rz`, 0.3 of the rune size for the Storm stone); the back is plain stone again.

## Match to the painting (score from the painting's angle) and gates
| | IoU | region colour dE | detail ratio | weapon colour dE (gate 10) | bow gate |
|---|---|---|---|---|---|
| Storm L1 live (round 1 log) | 86.4 % | 15.7 | 0.64 | - | - |
| Storm L1 candidate | 88.0 % | 13.0 | 0.65 | - | - |
| Ballista L3 live (round 1 log) | 85.1 % | 13.2 | 0.79 | 21.8 (11-27 model) | covers 14 %, arc 4/16: FAIL |
| Ballista L3 candidate | 84.4 % | 11.5 | 0.79 | 13.8 | covers 26 %, arc 4/16: FAIL |
Weapon colour is still above the gate of 10 (the painting's weapon is warmer brown, L 36 a 20 b 25; ours L 44 a 11
b 18), but much closer than live. The bow gate fails the same way on live and candidate (its traced bow is the
older upright C pose; the flat bows the layout gate asks for can't cover it) - a gate to re-trace, not a new fail.
Layout gate passes (flat, mirrored, arc depth 0.42). Ballista L3 height 6.22 -> 6.55, muzzles y 5.84 -> 5.95.

Sheets: `storm_l1_pc_turntable_compare.png`, `ballista_l3_pc_turntable_compare.png` (painting | rows live v70,
candidate painted, candidate grey | columns turn angle), full 16-direction turntables `*_pc_turntable16*.png`,
`phone_before_after.png` (painting | live phone view | candidate phone view).

## Blind judges on the phone view (tower_judge.py, A/B coin flip, painting as reference; judge/)
| level | Codex terra x3 | Codex Astra (gpt-6-astra; 6.2 refused on this login) | kept |
|---|---|---|---|
| Storm L1 | after, after, after (read 5/6/5 vs 4/6/5; "small at this size") | before, narrowly (colours 7 vs 6) | kept, 3 of 4 |
| Ballista L3 | after, after, after (read 6/6/6 vs 4/4/4) | after (read 6 vs 5) | kept, 4 of 4 |
Gemini: quota exhausted all afternoon (429/503), no score.

## phone_measure.py, live -> candidate (film pdbefore -> pdafter)
| level | sharpness | value range | saturation | width/height |
|---|---|---|---|---|
| Storm L1 | 1.20 -> 1.15 | 1.14 -> 1.10 | 0.87 -> 0.88 | 0.93 -> 0.93 |
| Ballista L3 | 1.39 -> 1.40 | 1.25 -> 1.29 | 1.07 -> 1.06 | 1.28 -> 1.12 |
| mean of 15 | 1.23 -> 1.22 | 1.21 -> 1.21 | 1.06 -> 1.06 | 1.04 -> 1.03 |

## Light test (measure only, nothing committed): candidates on the same spot, all 15 levels
A = current Forest light, B = `Lighting.ShadowSoftness = 0.5`, C = Ambient (152,146,150) -> (168,162,166) and
OutdoorAmbient (182,175,180) -> (198,191,196). Pictures: `light_test_phone.png`; tables `phone_measure_pd*.md`.

| level | sharpness A / B / C | value range A / B / C |
|---|---|---|
| ranger 1 | 1.58 / 1.58 / 1.54 | 1.47 / 1.47 / 1.44 |
| ranger 2 | 1.32 / 1.33 / 1.32 | 1.07 / 1.06 / 1.05 |
| ranger 3 | 1.19 / 1.21 / 1.13 | 1.19 / 1.18 / 1.15 |
| ballista 1 | 1.19 / 1.19 / 1.11 | 1.22 / 1.22 / 1.17 |
| ballista 2 | 1.49 / 1.52 / 1.43 | 1.05 / 1.05 / 1.03 |
| ballista 3 | 1.40 / 1.35 / 1.35 | 1.29 / 1.23 / 1.27 |
| storm 1 | 1.15 / 1.15 / 1.08 | 1.10 / 1.11 / 1.06 |
| storm 2 | 1.18 / 1.17 / 1.15 | 1.37 / 1.36 / 1.33 |
| storm 3 | 1.31 / 1.31 / 1.27 | 1.10 / 1.10 / 1.05 |
| flame 1 | 1.39 / 1.39 / 1.35 | 1.26 / 1.26 / 1.22 |
| flame 2 | 1.10 / 1.10 / 1.07 | 1.30 / 1.30 / 1.27 |
| flame 3 | 1.13 / 1.10 / 1.09 | 1.32 / 1.29 / 1.29 |
| frost 1 | 1.00 / 1.02 / 0.92 | 1.18 / 1.17 / 1.12 |
| frost 2 | 0.99 / 0.98 / 0.93 | 1.10 / 1.09 / 1.06 |
| frost 3 | 0.93 / 0.93 / 0.88 | 1.12 / 1.12 / 1.08 |
| **mean** | **1.22 / 1.22 / 1.17** | **1.21 / 1.20 / 1.17** |

- Softer shadows (B) change nothing measurable: the cloud stand-in's "harsh shadow" lead does not hold in Roblox.
- Brighter ambient (C) closes about a fifth of the gap (sharpness 1.22 -> 1.17, value range 1.21 -> 1.17) on every
  tower, but the Flame Cannon level 3 then fails the yellow rule (15.8 % bright yellow-orange, limit 15) and the
  frost levels drop under the painting (0.88-0.93). If wanted, it needs Flame L3's gold toned down first.

## autotest (bash scripts/autotest.sh on this branch)
The game test runs through to `[AUTOTEST] DONE` with no failed step. The run exits 1 only on the gamepad test's
"Readable" check (11 HUD labels 7-9 px in a 750 x 635 Studio viewport); other threads' worktrees (anim, bosses) show
the same fail at that window size, so it is the test window, not this change.
