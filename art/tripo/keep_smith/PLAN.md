# Outpost blacksmith (keep_smith) — run plan

Lemp 2026-12-15 (card): "Tripo smith plus dummy"; 2026-12-17: "continue with the next codex tasks".
Slot: HubLayout.Smith (-29, 0, -20 from the hub centre, 6.5 studs, faces the plaza). Brief: art/tripo/items.py keep_smith.

Codex token rules (coordinator list, 2026-12-17): one 2x2 sheet in one call, Sol 6.2 medium, one style picture,
at most 2 repaints, one Codex job at a time (wait until the coordinator says Codex is free).

1. `python art/tripo/pipeline.py sheet keep_smith` — one Codex call, style picture art/ref3d/keep_forge_house.png.
   Claude checks the sheet (same smith in all 4 panels, hammer down at his side, nothing in front of the body).
   A repaint only if a panel is wrong: `pipeline.py views keep_smith "<what to fix>"` (max 2).
2. Tripo multiview with the four view_*.png: MCP `tripo2` first, `tripo` (account 1) when it is out; HD v3.5,
   face_limit 20000, texture detailed, pbr off. Log the account and task id in log.md.
3. `CODEX_JUDGE=0 python art/tripo/pipeline.py post keep_smith <glb> mv35` — kit, phone renders, turntable;
   Claude judges blind (phone / framing / shape / colour), all sides.
4. Upload ONLY after Lemp's typed go-ahead: new ids into Art.luau `keep_smith` and `paint_keep_smith`.
   Then autotest, film the forge at player height on phone size, PR into main.
