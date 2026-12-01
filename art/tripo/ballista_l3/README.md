# Ballista level 3 through Tripo (test, 2026-12-01)

One test of Tripo Studio's multiview-to-3D on the Ballista level 3 painting (`art/ref3d/tower_ballista_l3.png`),
measured against the live kit model (`art/models/tower_ballista_l3.fbx`, built 2026-11-27). Nothing here is in the game:
no Roblox upload, no publish.

## How it was made

1. **Four views** (`make_views.py`): Codex painted one 2x2 sheet from the painting (`views_sheet.png`), cropped to
   `view_front.png`, `view_right.png`, `view_back.png`, `view_left.png`. `gpt-6.2-astra` was refused ("not supported when
   using Codex with a ChatGPT account"), so this sheet is by **gpt-6-astra**. The views agree (bolts point at the
   viewer in front, right in the right view, left in the left view; banners on the same sides), so there was no repaint.
2. **Tripo** `tripo_multiview_to_model`: family hd, model v3.1-20260211, texture on, texture_quality detailed (4K),
   pbr off, face_limit 20000, triangles. Task `01a23289-e3b4-7063-816d-e2a58eab0039`, model
   `01a2328c-7943-7a8c-b82f-367b0c4ff2cf`, done in 2 min 50 s. Credits used: neither the tool nor the response reports
   a figure. Check the Tripo site.
3. **GLB**: Tripo's download is meshopt-compressed (`tower_ballista_l3_tripo_meshopt.glb`, 3.1 MB). Blender 5.2
   reads it directly. `glb_to_kit.py` turns it into the kit's form for the review scripts: one mesh, base centred,
   scaled to the live model's height, turned -90 degrees (Tripo's front came out facing +X). It also writes the plain,
   uncompressed `tower_ballista_l3_tripo.glb` (3.5 MB, same orientation and scale).

## The model

| | live kit model | Tripo |
|---|---|---|
| triangles | 8,993 (5 meshes) | **18,776** (1 mesh, under Roblox's 20,000 per MeshPart) |
| textures | 1024 body + four 512/256 part maps | one **4096** colour map (Roblox loads at most 1024: downscale before upload) |
| at the live height of 6.55 studs | footprint 9.3 x 12.0 studs (the bows reach out) | footprint 6.8 x 6.9 studs |

## Match scores from the painting's angle (`scripts/match_score.py`, same as `reviews/towers/review/scores.md`)

| | outline IoU | width profile off | region colour dE | detail ratio |
|---|---|---|---|---|
| live (re-measured today; scores.md has 82.8 / 15.4 / 12.5 / 0.65) | 83.1% | 16.1% | 10.9 | 0.82 |
| **Tripo** | **83.3%** | **12.0%** | **10.0** | 0.63 |

Gates: IoU 90%, colour dE 10, detail 0.85-1.3. Tripo has the closer outline width and colour (it meets the colour
gate). Its detail ratio is lower: its paint is softer and smoother than the painting's brushwork. Files:
`live_score.png` / `tripo_score.png` (painting | render | outline difference), `*_score_render.png`, `*_score.txt`.

## Blind judge (`scripts/tower_judge.py`, JUDGE_MODEL=gpt-6-astra, coin flip, painting as reference)

Three fresh calls on the phone-size stand-ins (`live_phone360.png` vs `tripo_phone360.png`). The judge was not told
which picture was which, and the description did not mention Tripo or "live". The full answers are in `judge.md`.

| 1-10, mean of 3 | reads at phone size | framing | shape vs painting | colours and materials |
|---|---|---|---|---|
| live | 4.7 | 6.7 | 3.7 | 3.0 |
| **Tripo** | **9.0** | **8.3** | **8.0** | **9.0** |

Tripo won all three calls. Its remaining flaws, as the judge listed them:
- the crossbows face the viewer straight on, so the bolts and stocks read less clearly than the painting's side profile
- the brass pivot brackets are half hidden under the weapons
- the bastion is a little taller and narrower than the squat painting

Caveat: these are offline stand-ins (`art/blender/phone_proxy.py`, run-camera angle), not in-game shots. The live
crossbows are shown in the fbx's rest pose.

## Pictures

- `compare_sheet.png`: columns painting / live / Tripo. Row 1 is the painting's angle; the next rows are front,
  right, back and left (the Codex view Tripo got in the first column).
- `live_turntable16_paint.png`, `live_turntable16_grey.png`, `tripo_turntable16_paint.png`,
  `tripo_turntable16_grey.png`: 16 frames each (`scripts/turntable16.py`).
- `phone_compare.png`, `*_phone120.png`, `*_phone360.png`: phone-size stand-ins at 120 px and 360 px tower height.

## Splitting it for the shooting animation (`split_check.py`)

The Tripo mesh is not one fused shell. It comes in 355 separate pieces: every stone, plank, banner and bracket is its
own closed piece.
- Above 70% of the height, the left crossbow is 42 pieces (1,646 triangles) and the right one 43 pieces (1,555). No
  piece joins the two crossbows, so a box cut per side (x < 0 / x > 0, above the parapet) separates them cleanly
  without cutting triangles.
- 17 pieces (about 1,040 triangles) cross the cut line: the brass mount brackets and the top of the parapet. They
  would stay with the tower as the fixed mount, and each crossbow turns about its axle (about 4.6-4.9 above the
  ground).
- The bolts are probably not their own pieces: they are painted into the stock's pieces. A flying bolt is better as
  a small separate part (the game already spawns its own bolt), and the stock keeps its painted bolt or loses it in
  a repaint.
- Risk: the texture under and behind each stock was never seen by Tripo. If a crossbow turns far from its rest pose,
  the hidden faces may show smeared paint. Fix: limit the turn, or touch those faces up.

So splitting is possible: two crossbow parts plus the tower, each keeping its UVs and the shared texture.

## Scripts

`make_views.py` (Codex views), `glb_to_kit.py` (GLB to kit fbx + paint, also the plain GLB), `review.py` (scores,
turntables, phone stand-ins for one model), `compare.py` (the two sheets), `measure.py` (triangles, size,
textures), `split_check.py` (loose pieces). The working copies of both models (fbx + paint) are in the
git-ignored `work/`.

## In the game (2026-12-01, Lemp: "publish it")

- `game_build.py` builds `game/tower_ballista_l3.fbx` to the kit's contract: `Body` (bastion and mounts, 15,575
  triangles), `Skin_barrel` and `Skin_barrel2` (one crossbow each, 1,646 and 1,555 triangles), all on one paint shrunk
  to 1024 (`game/tower_ballista_l3_paint.png`). Built at 6.55 studs, front toward -Y like the kit.
- New Roblox ids (the kit build's ids are left alone): model `136447625610856` (was 109141017214895), paint
  `85703245799252` for `paint_tower_ballista_l3`, `_barrel` and `_barrel2`. The old `_props`, `_gold`, `_barrel` and
  `_barrel2` paints left Art.luau. ArtService paints a `Skin_` part only when it has its own entry, so both crossbow
  entries point at the same paint; the first film without them showed white crossbows.
- TowerService LEVEL_LOOKS level 3: the same height (6.55); muzzles at the two bolt tips, `(1.20, 5.67, -2.56)` and
  `(-1.17, 5.67, -2.56)`. TowerLife turns, pulls and kicks each crossbow about its own centre, and the game's own
  flying bolt leaves from the muzzle.
- Autotest: every main step passed. The gamepad test failed only "Readable", the same as live v77. Two earlier
  gamepad runs also failed Dock and Upgrade, which was flaky: a third run and an unchanged v77 control both passed.
- Phone film (`scripts/film.ps1 -Mode phonehq`): `ingame/ballista_l3_phone_*.png` are the phone screen while level
  3 shoots, `ingame/ballista_l3_shots_zoom.png` is the tower enlarged across five frames, and `ingame/film_marks.txt`
  is the film's marks.
