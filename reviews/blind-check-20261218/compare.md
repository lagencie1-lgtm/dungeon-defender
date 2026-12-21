# Blind check compared: Claude vs Codex, 2026-12-18

Two independent checks of the core mechanics from the code and numbers (no art). Neither is a played phone run, so
feel, touch and real run length still need a real pass. Full texts: claude.md and codex.md in this folder.

## Both say this is good (keep it)
| Point | Evidence |
|---|---|
| Bosses give the hero a job the towers can't do | King: 3 hits break the charge. Golem: block rocks. Queen: 4 hits on an anchor |
| Every map asks a different question | armor, fire immune, splitting, blinking, flying, veiled |
| The Barricade is the deepest tower | on the path, breaks, 20 mana rebuild, two branches |
| Trying things is cheap | 100% refund for 10 s, then 70% |
| Boss loot you can follow | first drop sure, meter of 8, weapons that change how towers hit |

## Both say this needs work (ranked by how high both put it)
| # | Problem | Claude | Codex | The numbers |
|---|---|---|---|---|
| 1 | Towers are too shallow | #1 | #1 | 6 towers, 3 straight levels, 1 of them branches. Bloons TD 6: 25 towers x 3 paths x 5 tiers. Kingdom Rush: 4 towers, 8 specialisations, 18 abilities |
| 2 | No money decision in a run | #5 | #2 | 200 start, kills, fixed 40 + 10 x wave. About 2,820 mana in a Forest run. No income tower, no bonus for calling a wave early. TDS: Farm 200 cash, pays 100 a wave |
| 3 | Harder = only more health | #3 | #7 | 0.55 / 1 / 1.6 / 2.6, Mythic 10 = 16x. Same waves, same answer. Goblin King 5,408 HP on Normal, about 42,000 on Mythic 6 |
| 4 | The meta is much wider than the fight | #2 | #11 | gear, pets, mastery, atlas, guilds, raid, trading mostly add percent to the same few towers |
| 5 | Co-op has no structure | #7 | #9 | one shared mana pile, one shared 30 build points, +35% enemy health per player. Anyone can sell or upgrade anyone's tower |
| 6 | One road, few really different builds | #4 | #8 | all 5 maps have a single path and one entrance; wave groups come one after the other; Codex counts 3 build types |
| 7 | The hero's normal waves are flat | #9 | #3 | same 3 buttons from wave 1 to 10; 120-170 taps a minute on the attack button; no hero-to-tower combo except the Engineer |
| 8 | A leak is all or nothing | #12 | #10 | goblin takes 1 of 100 portal health, a boss takes 100. No last stand, no comeback tool |
| 9 | Maps 4 and 5 have no chase loot | #10 | #11 | boss weapons for 3 of 5 bosses, named Legendaries only on maps 1-3 |

## Only one of us found it
Codex only (I checked the first one in the code, it holds):
- 2x speed makes the hero weaker: enemies speed up, the hero still walks 20 studs/s (HeroService line 1339). At 2x a
  Runner does 32. The first-wave rescue maths ignores speed too. The 3x pass makes it worse.
- The tutorial ends after wave 1. Upgrading, combining towers, gear and pets are never taught. First pet egg costs
  600 gold, a first Normal win pays about 483 before the daily double.
- Long empty endings: Forest road 364 studs, Crypt 818. A slow enemy walks 91 s on the Crypt.
- Paid power: gems (Robux) hatch pets; a maxed Rainbow Void Drake gives 212.8% defender damage.

Claude only:
- No loadout choice: everybody brings every tower, so two players never arrive with different kits.
- Towers have no button of their own (no activated ability).
- Two runs on the same map play the same: no pick-1-of-3 boon, no modifiers, no elites.

## Where we differ
- Scores. Core loop depth: Claude 4, Codex 6. Long-term pull: Claude 5, Codex 7. First 10 minutes: 6 vs 5. Co-op: 4 vs 5.
- Money. I listed it as fair (odds, pity, dust, towers earned). Codex calls pet and unit hatches for gems paid
  combat power. I missed the 24 summonable defender variants (up to +30% damage, Units.luau). Codex is right that
  strength can be bought sooner; it stays inside the rules Lemp set on 2026-12-10 (odds, pity, free path).

## What the big games do, where both of us point at the same thing
- Bloons TD 6 / Kingdom Rush / Tower Defense X: an upgrade is a choice that changes what the tower does.
- Tower Defense Simulator: an income tower, so early safety is traded for late power.
- Dungeon Defenders: the hero class owns its own towers, so a team builds what one player can't.
- Random Dice / Rush Royale / Arknights: decisions keep coming during the wave, not only in the break.

## Suggested order (both checks put the first one on top)
1. Two branches at level 3 for every tower, plus a level 4. The Barricade already works this way.
2. Money and waves: an income choice, a bonus for calling the wave early, mixed waves, a second entrance on later maps.
3. Hero and co-op: each hero gets one tower combo, own build points per player (30 / 36 / 42 / 48), speed fixed for the hero.
4. Difficulty that adds rules (modifiers) instead of only health.
