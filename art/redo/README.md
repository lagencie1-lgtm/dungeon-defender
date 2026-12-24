# Pieces improved without new Tripo models (2026-12-24)
Not live yet. Each piece: `<name>.fbx` (the model, live size) and `<name>_paint.jpg` (its paint, 1024). `icons/`: the 2D pictures.
Built by `art/blender/redo_props.py`, `redo_towers.py`, `redo_gear.py`, `map_kit.py` (KIT_PLAIN=1) and `tree_painted.py` (TREE_2=1),
painted by `scripts/redo_paint.py`; what each one is: `reviews/redo-20261224/what.json`; scores: `reviews/redo-20261224/result.json`.
Before upload: split the glowing gem of the armour guards and weapons and the turning crossbows of the ballista into their own parts
(the live models have them as `c_255_255_255` and `Skin_barrel`), and set the lower height of the root barricades (7.6 instead of 9.5).

Keep the live version of the pieces in `reviews/redo-20261224/keep_live.json` (the new ones did not beat them on the hero or side by side).
The Riftkeeper bracer is one of them, so `BRACER_FLIP` in `HeroService.luau` has its live value; if the new bracer ships after all, empty that table.
