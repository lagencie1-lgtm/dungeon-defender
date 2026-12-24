# Bell Tower: Claude against Astra 6.3, both without Tripo (2026-12-24)
Same brief (`BRIEF.md`), same photo rig (`rig.py`), each builder alone from zero in Blender. `claude/` and `astra/` hold the scripts,
the paint and `model.glb` (objects `Body` and `Skin_bell`; the bell swings around its origin). Not in the game, nothing uploaded.
Rebuild Claude's: `blender -b -P claude/build.py -- 4096 24`. Astra's: `blender -b -P astra/craft.py`.
Blind result (`judge.json`): single scores 8.8 and 8.7 (live Tripo towers Mana Well 2 8.6, War Drum 2 8.9); side by side Claude's won 17 of 17.
Second version, `claude_star/` (Lemp: "show me yours with star and clapper"): star emblem on four sides, clapper below the rim, no helmet, 19,844 triangles; blind against the first version 11 of 12 (`judge_star.json`).
