# Blind check A (Claude), 2026-12-18

Written before Codex's check was opened. Based on the code and numbers (Config, GameService, State, Items), not on a
played phone run and not on the older research doc. Art and graphics left out on purpose.

## Good
1. Hero and towers need each other at bosses. Every boss has a job only a hero can do (break the King's charge with 3
   hits, block the Golem's rocks, cut the Queen's anchors) while towers hold the lane. Config.Enemies *.Charge/Throw/Bind.
2. Real counters. Armor (Ballista, King's Cleaver), fire immune, splitting slimes, blinking shades, flyers that the
   Flame Cannon and walls can't touch, veiled skeletons that need a Hex Lantern. Each map asks a different question.
3. The hero helps but can't carry: knockback resistance, test bar "goblin keeps 60% of its walk" (Config.Knockback).
4. Barricade is the one tower with real depth: on-path, breaks, rebuild, two branches (Thornwall / Rootwall).
5. A run is short (10 waves, 20 s breaks, 2x speed), full refund for 10 s after placing, 70% after.
6. Boss loot you can follow: guaranteed first drop, meter of 8, boss weapons that change how towers hit.
7. Fair money: towers are earned by winning maps, odds and pity on screen, dust as bad-luck net.
8. Target modes on towers (First / Strongest / Flying).

## Bad or weak (ranked by harm to the core loop)
1. Tower depth is thin. 6 towers (+1 map-only lantern), 3 linear levels each, only the Barricade branches. That is
   about 19 tower states. A level 3 Ranger is a level 1 Ranger with bigger numbers. There is no choice after placing.
2. The meta is far wider than the run. Gear, 12 pets with fusing, mastery, atlas, guilds, raid, trading, season,
   calendar, quests: all feed percent multipliers (Power, Command, Engineering) back into the same 19 tower states.
   More runs make the same build stronger, not different.
3. Difficulty is a health multiplier only (0.55 / 1 / 1.6 / 2.6, Mythic x1.2 per tier). Same waves, same answer,
   bigger numbers. It becomes a gear check, not a new puzzle.
4. Waves are sequential blocks on a single lane with one entrance: group 1 spawns fully, then group 2
   (GameService.runGame loop). Mixed pressure (runners arriving while a brute tanks) only happens by accident.
5. No economy decision. Mana comes only from kills and a fixed wave bonus (40 + 10 x wave). No income tower, no
   interest, no bonus for calling a wave early (skipBreak pays nothing). About 2,800 mana per Forest run against
   about 4,000 to max a full 30-point build, so the only question is "what do I upgrade next".
6. Tower roster stops growing after map 2. Ballista unlocks after map 1, Storm Obelisk after map 2, then nothing new
   for maps 3 to 5, Mythic, Endless. No loadout choice: everybody brings every tower.
7. Co-op has no structure. One shared mana pile and one shared 30-point limit (State.AddGold), +35% enemy health per
   extra player. A second player adds a hero but no extra build room, and a fast spender can empty the pile.
8. Towers have no moment of their own: no activated tower ability, no tower that changes while you watch. All the
   active play sits on the hero's 3 buttons.
9. No in-run growth for the hero: the same 3 abilities from wave 1 to the boss, nothing picked or unlocked mid-run.
10. Only 3 of 5 bosses carry a boss weapon (Storm Roc and Bone King missing from Config.BossRewards), and 4 heroes.
11. 10 waves x 5 maps = 50 authored waves; Endless replays them with more bodies (x1.5 count per round). No modifiers,
    no elite enemies, no random element between two runs of the same map.
12. Leak punishment is all or nothing: goblins take 1 of 100, a boss takes 100. Mid-run tension is low until wave 10.

## What the big games do that we don't
- Bloons TD 6: 3 upgrade paths x 5 tiers per tower, you may only go deep in one. Every tower is several towers.
- Kingdom Rush: 4 towers but each splits into 2 specialisations with buyable abilities; barracks with rally points;
  call the wave early for gold and cooldown.
- Tower Defense Simulator: loadout of 5 from a big roster, 40-50 wave modes, Farm tower economy, skip-wave bonus,
  modes with their own enemy sets (Hardcore).
- Anime Vanguards / ASTD: 6 unit slots, placement caps per unit, traits and evolutions that change a unit, story acts
  plus challenge modifiers; each player has their own money.
- Dungeon Defenders: hero class decides which towers you own; build phase vs combat phase; in co-op each class
  brings its own tower set, so a team builds something one player cannot.
- Random Dice / roguelite TDs: pick 1 of 3 upgrades between waves, so two runs never play the same.

## Where the core loop can grow (my ranking)
1. Give every tower a level 3 branch (the Barricade pattern already exists in Config.TowerStats) and one more level.
2. New tools instead of percents from the meta: tower unlocks on maps 3-5, a loadout of 5, hero class owns one tower.
3. Mixed waves, a second entrance or split lane on later maps, and difficulty that adds rules, not only health.
4. An economy choice: early-call bonus, and one risky income option.
5. Co-op with own purses and own build points, plus one team synergy.
6. A pick-1-of-3 boon between waves for run-to-run variety.

Scores: core loop depth 4/10, first 10 minutes 6/10 (from code only), long-term pull 5/10, co-op 4/10.

## Correction after both checks were open
I did not read src/shared/Units.luau: 24 collectible defender variants (4 per tower, Rare to Mythic) exist, picked
before a run in the Summon screen. So the roster does grow, but each variant is a stronger copy with one trick chosen
outside the run, not a choice inside it. And because summons and eggs can be paid with gems, "fair money" in my Good
list is too kind: see compare.md.
