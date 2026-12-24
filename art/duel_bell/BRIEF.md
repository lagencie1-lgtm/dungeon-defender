# Build a new tower: the Bell Tower

You are the 3D artist. Build one new defender for a friendly fantasy tower defence game on Roblox (Goblin Tower
Defense, players aged 9-13, mostly on phones). Make it from zero in Blender with your own Python scripts, both the
shape and the paint. The goal is a model that looks like a professional artist made it and that fits beside the
towers in refs.png (those are pictures of towers already in the game; use them for style only).

**The tower.** The Bell Tower tolls every few seconds. The ring of sound stuns every goblin close to it. This is its
middle upgrade level. A player must see "big bell in a tower" at once, at 100 pixels high. The rest of the design is
yours: be original, give it character, a strong silhouette and a reason for every part.

**Style.** Hand-painted fantasy: chunky, slightly crooked shapes with soft bevelled edges; painterly surfaces with
light and dark built into the paint (lighter top edges, darker creases, brush strokes, worn edges, wood grain, stone
variation); warm saturated colours. Palette: dark wood #46301E, brass #D6AA50, cream #F3E6C8 plus an accent colour of
your choice. Nothing that looks like plain Blender primitives, no flat single colours, no photo textures, no plastic
shine. All sides matter: the player walks around it.

**Rules**
- No Tripo, no other 3D generators, no downloaded or existing models, no image generation tool, no downloaded
  textures. Everything comes from your own scripts (Blender Python, numpy).
- Work only in this folder. Do not open other folders of this computer, except to run Blender.
- Result: `model.glb` with exactly two mesh objects: `Body`, and `Skin_bell` (the bell with its clapper; its origin
  is the point it swings around, and it must have room to swing 22 degrees around the Y axis).
- At most 20,000 triangles together. Exactly one paint picture (base colour), at most 1024 x 1024, shared by both
  objects and embedded in the glb. The game shows only this base colour: no normal, roughness or glow maps.
- 1 unit = 1 stud. Height 9 to 11, at most 7.6 wide and deep, base at z = 0, centred on the origin, front toward -Y,
  Z up in Blender. Only opaque, closed shapes, faces pointing outward.
- Blender: "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P script.py
- Photo rig (do not change it): blender -b -P rig.py -- model.glb shots quick
  It writes shots/hero.png, sheet.png (front, right, back, left), phone.png and report.json (its "problems" list must
  be empty). Without "quick" it adds more views.

**How to work.** Build, photograph, LOOK at the pictures yourself, name what is weakest, fix it, repeat. Do at least
five of these rounds, and go on until you would honestly give it 9 out of 10 beside the towers in refs.png. At the
end write notes.md: the design idea in two sentences, how the shape and the paint were made, the number of rounds.
