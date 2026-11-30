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
