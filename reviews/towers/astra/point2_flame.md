codex gpt-6-astra

Updated [tower_flame_detail.py](tower_flame_detail.py). Params and shared helpers are unchanged.

- **L1:** Gold stripes distract from the muzzle; the flat orange opening reads like a cap. Reduced three body bands to one wider gold band and separated orange-red fire from its brighter tongue.
- **L2:** Repeated gold rings fragment the bronze barrel; bright coals compete with the bore. Kept one wider barrel band, reduced drum studs, warmed the bore tongues, and made the coals ember-red.
- **L3:** Repeated barrel/drum stripes and yellow window tops compete with the twin mouths. Each barrel retains one wider body band plus its existing mouth band. Two drum bands become one wider band; collar studs drop from 16 to 6. Windows stay full-sized but orange-red.

Gold stays gold; bronze, warm wood, pale stone, structural geometry, and L3 barrel spacing are preserved.

Measured in Blender 5.2.2:

| Check | L1 | L2 | L3 |
|---|---:|---:|---:|
| Raw triangles, before → after | 3,678 → 3,390 | 8,118 → 6,870 | 14,792 → 10,124 |
| Barrel thickness at 720p | 64.3 px | 61.9 px | 60.4 / 60.7 px |

All three fast FBX exports and feature gates pass. L3’s median barrel gap is **7.2 px**, exceeding the **4 px** requirement. Structural vertex positions match the originals exactly.

After repainting, measure **bright yellow-orange below 15% of tower pixels** at the run camera; confirm bore/window fire is brighter than gold and stone. These colour targets still require painted in-game verification.
