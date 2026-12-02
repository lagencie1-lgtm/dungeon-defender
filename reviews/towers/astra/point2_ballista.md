codex gpt-6-astra

Implemented in [tower_ballista_detail.py](C:/Projects/RG-towers/tools/astra/p2_ballista/tower_ballista_detail.py). **Golden wood is the identity colour**; red becomes a subdued accent.

- **L1:** Stock and bolt merge into one brown stripe; gold collars and studs scatter attention. Darkened the stock and supports, lightened the bolt shaft, and changed fittings to quiet dark metal. The golden bow remains the focal point.
- **L2:** The orange wooden platform and bright crank compete with the weapon. Recoloured the full-size platform pale stone, giving L2 a raised foundation distinct from L1’s low ring. The bow now shares the golden identity. Twelve gear teeth merge into one larger, dark solid wheel; fittings lose their gold highlights.
- **L3:** Bright cradles, repeated stock bands and gold banner borders compete with the twin bows. Darkened the supports and fittings, muted the banners, and blended their borders into the cloth. **Bow size, shape, colours and weapon positions remain unchanged.**

Verified in Blender **5.2.2**:

- All **four weapon LAYOUT gates pass**: plane **0°**, asymmetry **0**, span/stock **0.90**; arc depth/span **0.60 / 0.60 / 0.42**.
- Every retained part’s bounding dimensions are unchanged except the enlarged L2 wheel.
- L2 mesh count: **182 → 170**. Helpers and params untouched.

Measure after repainting, at the same 32° run camera:

- Median stone/body separation: **≥20 L***; bow/body: **≥15 L***.
- Bright non-bow fittings: **≤3%** of visible tower pixels.
- Unlabelled half-phone-size level identification: **≥90% correct**, with **≤5% L1/L2 confusion**.

These are acceptance targets, not achieved visual scores. Repainted renders and an in-game phone pass remain unverified.
