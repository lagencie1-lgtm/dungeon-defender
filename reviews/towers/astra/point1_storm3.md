codex gpt-6-astra

Implemented in [tower_storm_detail.py](C:/Projects/RG-towers/tools/astra/p1_storm3/tower_storm_detail.py).

The three biggest phone-size problems, in order:

1. **The lightning disappears:** one small front-facing rune, partly buried in the sloping stone.
2. **Copper interrupts the symbol:** the loops obscure its zigzag silhouette.
3. **Small details compete:** diamonds and busy base textures weaken the painting’s clear emphasis on lightning.

Changes made exclusively for level 3:

- Added **four broad lightning runes**, one per face, correctly aligned to the stone. Each measures **1.63 studs wide × 3.2 studs tall along the face**, approximately **61% of the obelisk’s vertical height**.
- Moved both copper loops from **30%/62%** to **3%/15%** of obelisk height, below the main symbols.
- Removed the rune’s satellite diamonds, leaving **one uninterrupted bolt per face** and a narrow dark outline.

Blender 5.2 feature renders and the requested measurement now **pass**:

| Measurement | Before | After |
|---|---:|---:|
| Rune across, fourth-best view | 6.4 px | **26.4 px** |
| Rune across, worst view | — | **23.2 px** |
| Orb across | 59.9 px | **59.9 px** |
| Rune–orb gap, minimum across eight views | — | **31.2 px** |

All **eight directions** exceed both thresholds. [Measurements](C:/Projects/RG-towers/tools/astra/p1_storm3/feat/measurement.json) and [preview](C:/Projects/RG-towers/tools/astra/p1_storm3/feat/full_0.png) are saved.

Shared helpers and feature definitions are unchanged. No LAYOUT gate exists in these supplied scripts. Painting and in-game phone verification remain downstream.
