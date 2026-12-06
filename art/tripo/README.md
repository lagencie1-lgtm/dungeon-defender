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
