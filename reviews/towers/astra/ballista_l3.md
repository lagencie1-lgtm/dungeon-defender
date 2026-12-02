codex gpt-6-astra

The three biggest phone-size problems, in priority order:

1. **The bows read as chunky rings.** The latest render’s scalloped edges obscure the painting’s clean, sweeping wooden limbs.
2. **The strings overpower the openings.** Thick cream bands compete with the wood instead of outlining two taut crossbows.
3. **The firing direction gets lost.** Overlapping weapons and small, dark arrowheads weaken the painting’s clear “two loaded bolts” silhouette.

Implemented in [tower_ballista_detail.py](C:/Projects/RG-towers/tools/astra/ballista3/tower_ballista_detail.py):

- **Continuous main limbs and lamination:** replaced overlapping blocks with joined, chamfered mesh strips. Cross-sections taper from **0.68 × 0.50 studs** centrally to **0.38 × 0.34 studs** at the ends. Narrowest thickness projects to approximately **6 px at 45°**, above the 4 px target. Retained warm wood, dark recurves and iron caps.
- **Quieter strings:** reduced cord diameter from **0.393 to 0.160 studs**, approximately **10.2 → 4.2 px** at your scale. This restores visible space inside each bow.
- **Stronger arrowheads:** increased diameter **0.655 → 0.928 studs** and length **0.764 → 1.092 studs**, with lighter steel. Updated muzzle positions to match the extended tips.

Levels 1–2 retain their existing geometry and colours. Shared helpers and JSON are unchanged. Added level-3-only lookup of the existing project dependencies so this copied builder runs with the same command line.

**Verified:** Blender 5.2 fast FBX export succeeded; both LAYOUT gates passed, with zero asymmetry and arc-depth/span **0.42**. Pixel figures are geometric estimates; final baking, repainting and an in-game phone check remain unverified.
