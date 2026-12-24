# Pieces improved without new Tripo models (2026-12-24)
91 of the 114 are in the game (Lemp 2026-12-24 "merge and publish"). Each piece: `<name>.fbx` (the model, live size) and
`<name>_paint.jpg` (its paint, 1024). `icons/`: the 2D pictures. `game/<name>.fbx`: the same model with its gems, strings, turning
crossbows and crystals as their own parts (`art/blender/redo_split.py`): this is what was uploaded.
Built by `art/blender/redo_props.py`, `redo_towers.py`, `redo_gear.py`, `map_kit.py` (KIT_PLAIN=1) and `tree_painted.py` (TREE_2=1),
painted by `scripts/redo_paint.py`; what each one is: `reviews/redo-20261224/what.json`; scores: `reviews/redo-20261224/result.json`.
Upload: `python scripts/redo_upload.py upload` then `wire` (always new assets; ids in `ids.json`, the old id stays in Art.luau's comment).
After a change also run `art/blender/map_kit_boxes.py` + `scripts/map_kit_data.py` (map kit sizes) and `art/tripo/bracer_centre.py` (guards).
Sizes that changed with them: root barricade 7.65 high (was 9.5), rune ring 0.43, flowerbeds 1.8.

Keep the live version of the pieces in `reviews/redo-20261224/keep_live.json` (the new ones did not beat them on the hero or side by side).
The Riftkeeper bracer is one of them, so `BRACER_FLIP` in `HeroService.luau` has its live value; if the new bracer ships after all, empty that table.
