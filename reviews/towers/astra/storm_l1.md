codex gpt-6-astra

Changed [tower_storm_detail.py](/C:/Projects/RG-towers/tools/astra/storm1/tower_storm_detail.py) and [level 1 parameters](/C:/Projects/RG-towers/tools/astra/storm1/params/tower_storm_l1.json).

The top three problems, most important first:

1. **The lightning still reads like an attached symbol.** The previous cutter used the stone’s nominal depth, which didn’t guarantee contact with its surface. Stone and carving now share an actual face tilted **12° upward** toward the camera. The channel is **0.30 studs deep**, with glow **0.10 studs recessed** and dark violet walls. The bolt is **1.65 studs tall × 1.11 wide**—approximately **36 × 29 pixels** from a front-facing 45° camera at your scale.

2. **The pointed rock reads like a crystal instead of the painting’s heavy boulder.** Replaced it with a broad, asymmetric slab and blunt crown: **4.4 studs tall**, approximately **3.9 wide before beveling**, with **0.20-stud chipped edges**. A warmer, darker stone base colour separates it from the bright footing.

3. **The timber and gold lack the painting’s weight.** Braces are now **1.05 studs wide**, **1.75–1.95 tall**, and splay outward **0.22 studs** at their feet. Gold bands are **0.50 studs tall**, with **0.28-stud-diameter rivets**, positioned visibly around the wood.

Blender **5.2.2** completed the full bake/export: **2,342 triangles**. Checks confirm solid stone behind every glowing tip and unchanged level 2/3 geometry. Shared helpers remain untouched.

[45° preview](/C:/Projects/RG-towers/tools/astra/storm1/_verification/phone.png). Painting and an actual phone playtest remain to verify the final appearance.
