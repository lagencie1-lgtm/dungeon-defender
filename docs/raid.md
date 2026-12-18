# Raid of the Week (2026-12-16)

Why: the core-loop test scored social pull 3/10 and first-month depth 4/10. A weekly raid gives friends a reason
to play together and a reason to come back every Monday. Lemp: guilds and the Atlas first, then the raid, "as I think
the raid will need the most graphical work". This build is the code; the art list is below.

Rules and numbers: `src/shared/Raid.luau`. Server: `src/server/RaidService.luau`. Screen: `src/client/Raid.client.luau`.

## What the player sees
- **Raid of the Week** card among the modes on the map table ("The Warlord's Camp · 1-4 heroes").
  Picking it sets the raid's map and difficulty and opens the Raid screen. A player without a Hard win gets the
  screen with "Win any map on Hard to open the raid" (they can still join a friend's raid: runs are server-wide).
- **Raid screen:** the raid's name and map/boss, the rules in three lines, your week ("Not won yet: your first win
  gives a Legendary chest" / "Won this week, best 11:42, your team is #3"), the weekly track with the next reward,
  the board of the week's 10 fastest teams, and a "Pick the raid" / "Start the raid" button.
- **The run:** 8 waves = the map's waves 3-9 with 40% bigger crowds and 15% shorter gaps (each keeps the strength of
  its map wave), then the boss wave. Counts as Hard everywhere (loot luck, item level), monsters x1.25 health on top,
  start mana 450 (waves 1-2 and their mana are skipped).
- **The co-op job, the Seals:** the raid boss has x2.5 health. At 70% and at 35% it stops at the mark (no hit skips
  past it), raises a shield ("Shielded · Seals 0/3" over it) and Seals appear on the road's side, 28 and 52 studs
  ahead of and behind it: one per hero, 2 to 4. Defenders can't hit Seals; 6 hero hits break one. After the first
  breaks, the rest must break within 6 s (10 s for a solo hero), or the broken ones come back. All broken: the shield
  falls, the boss staggers 8 studs back and takes x2 damage for 6 s. Not broken in 30 s: the shield falls by itself
  and the boss heals 8%. While shielded it walks at 40% and starts no charge, vent, throw, chain or slam, so the team
  can split up. Its own two jobs (charge, vent, chains, lightning) run as usual the rest of the time.
- **Win:** the Raid Chest (its own title on the reveal). First raid win of the week: Legendary or better + 60 gems;
  later wins: Epic or better. With friends everyone gets one more item: Rare+ with 2 heroes, Epic+ with 3-4. The boss
  still drops its own Boss Chest and weapon meter as on its map.
- **The weekly track** (weeks with at least one raid win, never reset): 1 title Raid Rookie, 2 100 gems, 4 Raider's
  Cape, 6 200 gems, 8 title Raid Veteran, 12 Raid Legend Cape + title Raid Legend. Handed over on the win.
- **The board:** OrderedDataStore `RaidTime_W<week>`, key = the team's user ids, value = clear time in **game**
  seconds (Clock), so the 3x speed pass never helps on the board (6A: money never buys power over others). Skipping
  breaks is the skill. In Studio without API access the board lives in memory.
- **Guilds and ranked** (PR 46 and PR 47): a raid win adds 30 guild points (+50 for the week's first) and 25 ranked
  points (+25 for the week's first) on top of the run's own. RaidService finds GuildService/AtlasService by name, so
  this switches on by itself when those PRs are merged; nothing breaks without them.
- Nothing here is sold. No countdown: the screen never shows time left in the week.

## Rotation (Monday 00:00 UTC, same week as the weekly event and guild week)
Each raid has its own boss (Lemp 2026-12-16, card: "brand-new raid bosses"), with its own mix of the two-job attacks:

| Raid (map) | Raid boss | Fight |
|---|---|---|
| The Warlord's Camp (Cursed Forest) | Grubnak the Warlord | charges a defender, calls 2 Absolute Units every 13 s |
| The Colossus Forge (Magma Fortress) | The Forge Colossus | vent opening, 3 molten rocks at once from half health, Obsidian Knights |
| The Prism Hall (Crystal Caves) | The Prism Matriarch | chains held by anchors, crystal shards to block, blinks, Gloomlings |
| The Tempest Eyrie (Stormspire Cliffs) | The Tempest Wyrm (flies) | 3 lightning bolts, charges from the air, young Rocs |
| The Tyrant's Vault (Sunken Crypt) | The Bone Tyrant | charges, chains (two from half health), Veiled Skeletons |

Numbers: `Config.Enemies` GoblinWarlord / ForgeColossus / PrismMatriarch / TempestWyrm / BoneTyrant (cloned from the
map boss, then changed). Each has `OwnModel = "raid_*"`: until that Tripo model is uploaded it wears its map boss's
model (EnemyService falls back), so the raid always plays. Week of 2026-12-14: the Colossus Forge.

## Art the raid needs (Codex paints; Claude judges blind; Tripo for models, account 2 first)
In order of what a player sees first:
1. **Raid Seal stone** (Tripo, painted, brief `raid_seal` in `art/tripo/items.py`): a waist-high rune stone with a glowing crack, readable from the battle camera
   on a phone; one model, its glow tinted per raid. Now: the Shadow Anchor's look.
2. **Five new raid bosses** (Lemp picked brand-new bosses): Tripo models with Codex paintings first, briefs in
   `art/tripo/items.py` (`raid_goblin_warlord`, `raid_forge_colossus`, `raid_prism_matriarch`, `raid_tempest_wyrm`,
   `raid_bone_tyrant`), rigged like their map bosses. Upload ids go in `Art.Models` under those names; no code change.
3. **Shield on the boss**: a painted translucent shell texture for a sphere around it while shielded. Now: text only.
4. **Raid Chest**: a painted reveal image (`chest_raid`, the reveal now uses `chest_open`) and later a 3D chest at the
   boss's fall spot.
5. **Raid card and screen header**: one painted banner per raid (5), same style as the map cards.
6. **Raid capes**: painted cape textures for Raider's Cape and Raid Legend Cape (now colour capes).
7. **Raid entry in the Outpost** (open question): a raid gate or war table, maybe in the guild corner the guild thread
   suggested. Now: the mode card on the map table only.

## Checks
- `bash scripts/autotest.sh`: step "raid of the week" (every raid's boss is marked once in its waves, the Hard-win
  gate, map/difficulty/start mana/wave count, the boss stops at 70%, 2 Seals for a solo hero, shield blocks hits,
  defenders can't hit Seals, breaking both drops the shield and staggers, the second mark is set, the win counts once,
  gives the title and first-clear gems, the board and screen show it, the screen opens on the device).
- Written without Studio (cloud): needs the PC autotest, a phone and controller pass of the Raid screen and a
  two-player live test of the Seals (both heroes, the 6 s window).
- Tune after real play: Raid.Health, Raid.BossHealth, Seals.Window. The test bot can't play the Seals, so a full
  bot raid run will lose; that is expected.

## Making the raid art (Lemp 2026-12-17: "use codex and tripo for the new bosses")
Codex paints only (Sol 6.2, medium); Claude judges every step blind. Tripo: account 2 (`tripo2`) first. One Codex job
at a time. Plan, about 9 Codex calls (15 at most with 2 repaints per piece):
1. `python art/tripo/pipeline.py concepts raid_goblin_warlord raid_forge_colossus raid_prism_matriarch raid_tempest_wyrm raid_bone_tyrant raid_seal`
   (1 call, a 3x2 sheet cropped into each `<id>/hero.png`). Claude checks each concept; a weak one gets one repaint
   alone (`pipeline.py hero <id>`).
2. `python art/tripo/pipeline.py views <id>` for each passed concept (6 calls), then Tripo multiview per model.
3. `python art/tripo/pipeline.py post <id> <glb> tripo`: renders only; Claude scores them blind (the Codex judge only
   with `CODEX_JUDGE=1`). Rig like the map bosses.
4. `python art/tripo/pipeline.py flat raid_items` and `flat raid_banners` (2 calls): chest picture, shield texture,
   2 capes, 5 banners, in `art/tripo/_flat/<sheet>/`.
5. Upload (only on Lemp's typed go), wire ids (`game_upload.py wire`), then the small hookups for shield, banners and
   capes.
