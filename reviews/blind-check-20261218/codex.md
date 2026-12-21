# Blind check B (Codex, gpt-6.2-sol, medium effort, web search on), 2026-12-18

Prompt: reviews/blind-check-20261218/codex_prompt.txt. Codex did not see check A.

A. WHAT IS GOOD

1. The hero has a genuine purpose.

   This is the game's strongest differentiator. Swordmaster fights crowds, Rune Mage controls groups, Beast Hunter specializes in single-target damage and Engineer strengthens defenders.

   Engineer's Overclock increases nearby tower attack speed by 60% for six seconds, with a 14-second cooldown. That creates a meaningful interaction between hero positioning and tower placement.

   Evidence: Config.luau, HeroService.luau, TowerService.luau.

2. Bosses require active participation.

   - Goblin King: interrupt his charge with three hero hits within six seconds.
   - Molten Golem: exploit a 4.5-second vulnerability window and intercept projectiles targeting towers.
   - Shadow Queen: destroy anchors requiring four hero hits.
   - Storm Roc: intercept lightning while defending against flying enemies.
   - Bone King: interrupt charges and handle invisible reinforcements.

   Breaking certain boss attacks increases damage taken by 50%. Defenders can continue fighting while heroes solve the boss mechanic.

   Evidence: Config.luau, BossService.luau, EnemyService.luau.

3. Maps have genuine mechanical differences.

   - Magma Fortress introduces armor, burn immunity and splitting enemies.
   - Crystal Caves introduces teleporting enemies and larger swarms.
   - Stormspire Cliffs introduces flying enemies that bypass barricades and Flame Cannons.
   - Sunken Crypt introduces invisible enemies that require detection or hero attacks.

   Armor subtracts a fixed amount per hit, up to 75% of incoming damage. This makes heavy attacks valuable against armored enemies.

   Evidence: Config.Enemies, Config.Maps, EnemyService.Damage, EnemyService.TowerTargets.

4. Barricades introduce an interesting defensive mechanic.

   The 70-mana barricade has 450 starting health. Enemies accumulate against it, creating opportunities for area damage. It has two final specializations, Thornwall and Rootwall.

   Destroyed barricades cost 20 mana to rebuild and take 30 game seconds to recover.

   Evidence: Config.Barricade, TowerService.Rebuild, EnemyService.luau.

5. Experimenting with placement is inexpensive.

   Towers can be sold for 100% of their purchase and upgrade costs before wave one or within ten seconds of placement or upgrading. Afterwards, the refund is 70%.

   This is particularly appropriate for children learning through experimentation.

   Evidence: Config.RefundWindow, Config.SellRefund, TowerService.Sell.

6. The targeted loot system is genuinely strong.

   Named Legendaries have a 50% chance per successful applicable run and a guarantee by the third victory. Boss weapons have guaranteed first rewards and repeatable progress meters.

   Gear introduces functional effects including armor breaking, crowd slowing, explosions and marking enemies for 25% additional defender damage.

   Equipment upgrades transfer when replacing gear. Players can save three equipment sets.

   Evidence: Loot.luau, Items.luau, Config.BossRewards, HeroService.luau.

7. The game has substantial long-term goals.

   Five maps, five difficulty categories, 75 Atlas stars, three challenge types, Endless, Boss Rush, weekly raids, four heroes, level-50 progression, ascension, rebirths, pet evolution and monthly ranked rewards.

   Guilds support 20 members and five shared weekly reward milestones.

   There is plenty of content to pursue.

   Evidence: Config.luau, Atlas.luau, Store.luau, GameService.luau.

8. The first-wave rescue is a clever tutorial mechanic.

   Eight ordinary goblins and one 60-HP Sneak introduce the relationship between towers and heroes. The Sneak threatens eight portal health and provides five gems when defeated.

   RescueService calculates an interception position for each hero. The tutorial uses actual buttons and placement guidance, and the mobile HUD provides a legal placement preview.

   Evidence: Config.ForestWaves, RescueService.luau, Tutorial.client.luau, Hud.client.luau.


B. WHAT IS BAD OR WEAK

Ranked by damage to the core gameplay. These are source-based design judgments. Actual win rates, completion times, touch usability and player retention require playtesting.

1. The tower system has insufficient strategic depth.

   There are seven base tower types, six available on most maps, and four available to a new Forest player.

   Each has three levels, including its initial placement. Only the barricade has branching upgrades.

   The following shows unmodified base tower statistics:

   | Tower | Placement cost | Total max-level cost | Base DPS, level 1 → 3 |
   |---|---:|---:|---:|
   | Ranger | 60 | 260 | 10 → 43.6 |
   | Flame Cannon | 120 | 420 | 6.3 → 21.7 per target, plus burn |
   | Frost Crystal | 90 | 320 | 2 → 8.75 per target, plus slow |
   | Storm Obelisk | 160 | 540 | 9.2 → 28 per target, plus chains |
   | Ballista | 200 | 670 | 23.3 → 87.5 |
   | Barricade | 70 | 290 | Blocking and specialized effects |
   | Hex Lantern | 70 | 290 | Detection and damage amplification |

   Ballista reaches 175 nominal DPS against bosses at maximum level.

   The common upgrade decision is simply purchasing more damage, range and attack speed. The player rarely changes how a tower functions during a match.

   Summoned unit variants do add effects. TowerService implements burn, chill, stun, splash, chaining and overcharge. Their complete roster and balance cannot be established from the permitted files.

   Evidence: Config.Towers, TowerService.Upgrade, TowerService.unitTrait.

2. The economy has almost no investment strategy.

   Starting mana is 200. Players receive mana for killing enemies and an automatic bonus of 40 + 10 × wave number.

   The Forest economy, assuming every enemy is killed and no weekly modifiers apply:

   | Wave completed | Mana earned that wave | Total mana generated, including starting mana |
   |---:|---:|---:|
   | 1 | 97 | 297 |
   | 3 | 188 | 601 |
   | 5 | 172 | 943 |
   | 7 | 267 | 1,510 |
   | 9 | 485 | 2,315 |
   | 10 | 505 | 2,820 |

   A new player can start with three Rangers or a Ranger and Flame Cannon.

   There is no dedicated economy tower, interest system, meaningful investment mechanic or risk-reward spending decision. Certain pets generate small amounts of mana.

   Most economic decisions reduce to spreading towers versus upgrading existing ones.

   Evidence: Config.StartGold, Config.WaveBonusGold, Config.Enemies, GameService.onKilled, GameService.runGame.

3. Hero combat risks becoming repetitive button tapping.

   A starting Swordmaster's normal attack delivers 12 damage every 0.5 seconds, equivalent to 24 nominal DPS against one target.

   A Beast Hunter delivers 11 every 0.35 seconds, equivalent to 31.4 DPS. A Rune Mage delivers 14 every 0.6 seconds.

   On mobile, using these attacks at maximum frequency means approximately 120 Sword attacks or 171 Hunter attacks per minute. Hud.client.luau binds the primary attack to individual button activations.

   Abilities have fixed cooldowns. There is little resource management, attack-combo progression or interaction requiring decisions between those cooldowns.

   Boss fights provide a welcome exception. Normal waves need more of that interactive design.

   Evidence: Config.Hero, Config.Heroes, HeroService.ready, Hud.client.luau.

4. Game speed potentially undermines the game's most distinctive mechanic.

   Free players get 1× and 2× speed. A 249-Robux pass adds 3×.

   Enemy movement scales with game speed. Hero movement is set to 20 studs per second, and hero attack cooldowns use real server time.

   Consequently:

   | Enemy | 1× | 2× | 3× |
   |---|---:|---:|---:|
   | Goblin | 9 | 18 | 27 |
   | Runner | 16 | 32 | 48 |
   | Sneak | 12 | 24 | 36 |
   | Hero movement | 20 | 20 | 20 |

   The rescue interception calculation also omits game speed.

   A faster match can therefore make heroes relatively weaker, interception harder and boss response windows shorter. Tower projectile delays additionally use real time in several places.

   Speed is changing balance as well as pacing.

   Evidence: EnemyService.Start, HeroService.ready, HeroService.onCharacter, RescueService.catchSpot, TowerService.shoot, Store.GamePasses.

5. The first ten minutes teach too little and deliver rewards too late.

   The likely new-player experience:

   - Find the starting circle or Start Run button.
   - Place one guided Ranger.
   - Start wave one.
   - Attack goblins and possibly rescue the Sneak.
   - Tutorial ends.
   - Complete the remaining nine waves with general guidance.

   The tutorial never explicitly teaches upgrading, effective tower combinations, targeting, gear selection, assigning stat points or hatching a pet.

   Wave one produces only 97 mana in the baseline economy. The cheapest egg costs 600 persistent gold. A full Normal Forest victory generates approximately 483 base persistent gold from waves and kills, before bonuses.

   The first daily victory doubles that reward, so a first pet is attainable. However, the child must first complete much of the game's full loop.

   There is no guaranteed short introductory mission or guaranteed gear reward shown within the first few minutes in these files.

   Evidence: Tutorial.client.luau, Config.Eggs, GameService.EndGame.

6. Wave pacing contains too much potential downtime.

   Forest has 233 scheduled enemies over ten waves.

   Total scheduled spawning time is approximately 188 seconds. Default preparation breaks contribute another 215 seconds, or 3 minutes 35 seconds.

   That gives 6 minutes 43 seconds before accounting for remaining enemies travelling towards the portal, boss battles and transitions. Players can skip breaks.

   The Forest path is 364 studs long. Crystal Caves is approximately 795 studs and Sunken Crypt approximately 818.

   A basic 9-speed enemy takes about 40 seconds to traverse Forest and would take 91 seconds on the Crypt path.

   Long paths combined with the requirement to eliminate every enemy before advancing can create slow, uneventful endings to waves.

   A reasonable target for this audience is a satisfying 8–12-minute standard run. Actual current duration requires measurement.

   Evidence: Config.Path, Config.Waves, Config.BreakTime, GameService.runGame.

7. Most difficulty increases are numerical.

   Enemy health multipliers are:

   - Easy: 0.55×
   - Normal: 1×
   - Hard: 1.6×
   - Insane: 2.6×
   - Mythic 1: 3.12×
   - Mythic 6: 7.76×
   - Mythic 10: 16.10×

   Regular wave health increases linearly by 12% of base health per successive wave. Wave ten applies 2.08× health.

   The Normal solo Forest Goblin King therefore has 5,408 HP. On Mythic 6, he has approximately 41,984 HP before weekly modifiers.

   Campaign compositions remain the same across difficulties. Endless repeats the original wave sequence, increasing counts and reducing spawn gaps.

   This encourages gear grinding and raising damage output until players overcome the next numerical wall.

   Evidence: Config.Difficulties, Config.Mythic, GameService.runGame.

8. There are too few fundamentally different build archetypes.

   The entire team has 30 build points, allowing up to:

   - 15 Rangers
   - 10 Flame Cannons
   - 10 Frost Crystals
   - 7 Storm Obelisks
   - 6 Ballistas
   - 15 Barricades

   The most obvious strategies are ranged damage, barricade-plus-area-damage, and heavy damage with crowd control.

   These are three plausible build archetypes. Their viability across difficulties has yet to be demonstrated.

   Towers can be placed freely beside the path, with six-stud spacing and terrain restrictions. Barricades have special on-path rules. All five maps use a single primary path.

   The majority of ordinary placements are improved by covering multiple sections of that path. There is limited reason to fundamentally redesign a successful build.

   Evidence: Config.BuildLimit, Config.BuildPoints, Config.Maps, TowerService.CanPlace.

9. Co-op encourages carrying more than teamwork.

   Two players face 1.35× enemy health. Four face 2.05×.

   Starting mana remains 200. The team still has 30 build points.

   Four heroes provide substantially greater active combat capability and can handle simultaneous boss mechanics. However, ordinary tower building is a shared spending exercise.

   The server's upgrade and sell functions accept actions without checking tower ownership. Players can also independently skip preparation or change speed.

   A veteran can dominate all construction decisions while a new player follows and attacks occasionally.

   Engineer support, raid seals and simultaneous boss attacks provide real cooperation. Ordinary waves need more shared responsibilities.

   Evidence: Config.HealthPerExtraPlayer, GameService.StartRun, GameService.Start, TowerService.Upgrade, TowerService.Sell.

10. Failure has insufficient comeback mechanics.

    The default portal has 100 health. Ordinary goblins remove one health, Brutes five and campaign bosses 100.

    This produces a particularly harsh outcome where an otherwise perfect Normal Forest game can be lost when its final boss leaks.

    Losing does pay partial gold and gems. Selling towers and rebuilding walls permit some recovery. Portal damage also accumulates danger over the run.

    There is no dedicated last-stand mechanic, limited emergency reinforcement or recoverable boss breach evident in the run logic.

    Evidence: Config.PortalHealth, Config.Enemies, GameService.onLeaked, GameService.EndGame.

11. Meta progression has grown wider than the underlying combat system.

    The player has many simultaneous progression systems:

    - Hero levels, four allocatable stats, rebirth and ascension.
    - Five equipment slots, six item rarities, ten upgrade levels and three awakening steps.
    - Twelve pet species, ten pet levels, evolution, fusion and three equipped pet slots.
    - Tower unlocks, summoned units and mastery.
    - Atlas, challenges, quests, ranked seasons, raids, guild objectives and trading.

    Much of this adds numerical power. Gear increases Command and Engineering, which directly multiply tower damage and attack rate.

    Later maps also lack equivalent targeted loot. Loot.Named defines nine named items across the first three maps. Config.BossRewards defines three signature boss weapons across five campaign bosses.

    Tower mastery requires 500 and 2,500 kills and primarily grants cosmetic recognition.

    The ranked system accumulates points from repeated runs. Trading Plaza exists, but trade validation and the full summon and raid economies are outside the permitted source scope.

    Evidence: Items.luau, Loot.luau, Mastery.luau, Atlas.luau, Config.luau, TowerService.boosted.

12. Monetization sells substantial combat progression.

    Gems are purchasable with Robux and can buy pet eggs.

    The Crystal Egg costs 100 gems per hatch and includes a 0.4% Void Drake chance, with a pity threshold of 60.

    A Void Drake provides 14% Command. At level ten, evolved and Rainbow, its configured bonus is:

    14% × 1.9 × 2 × 4 = 212.8% Command.

    HeroService and TowerService apply this bonus to defender damage.

    Other purchases accelerate XP, gold and loot collection. The 3× speed pass also offers faster farming potential.

    Earned towers, disclosed egg odds, pity and deterministic pet-dust purchases are positive fairness measures. Nevertheless, paid hatches purchase access to combat power, which is especially concerning for a game targeting nine-year-olds.

    Evidence: Store.Products, Store.GamePasses, Config.Eggs, Config.PetBonusValue, HeroService.RefreshStats.


C. WHAT THE BIG GAMES DO THAT WE DO NOT

1. Bloons TD 6 — Deep tower specialization.

   25 tower types, each with three upgrade paths and unique abilities. Crosspathing creates further combinations, with Paragons supplying late-game power goals.

   Heroes Tower Defense has seven base towers, three levels each and one branching tower.

   BTD6 makes choosing how a tower develops a central part of every match. Its Steam reviews are 97% positive at the time of this review.

   [Source](https://store.steampowered.com/app/960090/Bloons_TD_6/)

2. Kingdom Rush and Tower Defense X — Upgrades that change functionality.

   Kingdom Rush achieves considerable depth with just four base tower types, eight specializations and 18 tower abilities. Reinforcements, spells and movable soldiers give players tactical responses during waves.

   Tower Defense X offers over 40 towers, dual upgrade paths, tower health and enemies capable of destroying defenses.

   Heroes Tower Defense has the same foundation in its barricade and boss attacks. It needs to extend those meaningful choices to ordinary towers.

   [Kingdom Rush](https://store.steampowered.com/app/246420/Kingdom_Rush_Tower_Defense/) · [Tower Defense X](https://towerdefensex.wiki/players/towers-overview/)

3. Tower Defense Simulator — Economic planning and support networks.

   Its Farm costs 200 cash at level one and produces 100 per wave. Players decide how much early defense they can sacrifice for stronger late-game income.

   Commander provides an active attack-speed buff that players can coordinate between multiple towers.

   Heroes Tower Defense starts with 200 mana and relies largely on predetermined income. Engineer's Overclock is a good starting point for more support interactions.

   [Farm](https://tds.wiki/w/Farm) · [Commander](https://tds.wiki/w/Commander)

4. Toilet Tower Defense and Garden Tower Defense — Collecting changes the player's army.

   TTD builds retention around collecting units, constructing teams, trading and obtaining desirable upgrades. Its recent beginner tutorial walks players all the way through upgrading units and completing their first summon.

   Garden Tower Defense connects different modes to collecting plant units, with Seeds funding crates and survival and PvP offering different activities.

   Heroes Tower Defense has allied systems, including free unit summons. Its opportunity is making the first meaningful army improvement arrive much sooner.

   [TTD beginner guide](https://9to5gaming.com/toilet-tower-defense-beginners-guide/) · [Garden Tower Defense modes](https://techwiser.com/garden-tower-defense-modes/)

5. Anime Vanguards, Anime Defenders and All Star Tower Defense — Character-specific progression.

   Anime Vanguards offers content-specific unit drops and evolution paths.

   Anime Defenders sends players into particular challenges to acquire materials needed to evolve specific units.

   All Star Tower Defense unlocks new attacks through in-battle upgrades.

   These systems create reasons to acquire a particular character and then learn how to play it. Heroes Tower Defense already does this well with boss weapons. Equivalent progression should extend further into the defender roster.

   [Anime Vanguards](https://allthings.how/anime-vanguards-on-roblox-how-to-get-and-equip-units/) · [Anime Defenders](https://www.droidgamers.com/guides/anime-defenders-star-rifts-guide/) · [All Star Tower Defense](https://www.roblox.com/games/4996049426/All-Star-Tower-Defense)

6. Dungeon Defenders — Genuine class specialization.

   Four original hero classes each have their own defenses, attacks and skill trees. Players combine class-specific towers to create a powerful defense.

   Certain missions involve defending moving objectives or attacking enemy encampments.

   Heroes Tower Defense also has four heroes, but they share the same fundamental tower arsenal. Engineer has the clearest teamwork role.

   Dungeon Defenders has maintained approximately 92% positive English Steam reviews.

   [Source](https://store.steampowered.com/app/65800/Dungeon_Defenders/)

7. Plants vs. Zombies and Arknights — Positioning as a tactical puzzle.

   PvZ uses five-lane defenses, sunlight production, specialized enemy counters and one-use emergency lawnmowers. Pool, night and rooftop stages change construction rules.

   Arknights generates one deployment point per second in standard stages. Players manage unit blocking capacity, deployment limits, attack directions, healing and redeployment.

   Both make location, timing and composition meaningful. Heroes Tower Defense's five single-path maps offer much simpler spatial decisions.

   [Plants vs. Zombies](https://akamai.cdn.ea.com/eadownloads/u/f/manuals/GAME-PVZ/en_US_readme.html) · [Arknights](https://arknights.wiki.gg/wiki/Team_building)

8. Random Dice and Rush Royale — Decisions continue throughout the battle.

   Random Dice uses a five-dice deck with ongoing summoning, merging and upgrading.

   Rush Royale uses a 15-cell battlefield where merging creates unpredictable results. Players must continuously adapt their defenses and manage scarce space.

   The transferable lesson is frequent, interesting decisions throughout a match. Heroes Tower Defense has plenty of repetitive combat inputs but comparatively few evolving strategic decisions.

   [Random Dice](https://apps.apple.com/us/app/random-dice-defense/id1462877149) · [Rush Royale](https://en.wikipedia.org/wiki/Rush_Royale)


D. TOP 5 CHANGES TO RAISE THE CORE LOOP

1. Give every tower two meaningful specializations.

   Highest priority.

   Introduce four levels, with a specialization at level three.

   | Tower | Specialization A | Specialization B |
   |---|---|---|
   | Ranger | Rapid fire, +70% attack speed | Piercing arrows, hit 3 enemies |
   | Flame Cannon | Burning ground lasting 5 seconds | Heavy explosive damage, 12-stud radius |
   | Frost Crystal | 75% movement slow | Enemies take 25% more damage |
   | Ballista | 2.5× boss damage | Armor-piercing, hits 3 aligned enemies |
   | Storm Obelisk | Chain to 8 enemies | Every fourth hit stuns for 1.5 seconds |
   | Barricade | Thornwall | Rootwall |
   | Hex Lantern | Wider detection | Stronger damage amplification |

   Increase the total cost of maximum-level towers by around 15–25% initially and rebalance the wave economy accordingly.

   Target 14 clearly differentiated end-state tower specializations. Each should have situations where it is preferable.

2. Make the first five minutes a complete miniature adventure.

   Create a one-time, three-wave introductory mission lasting 3–4 minutes.

   - Within 30 seconds, place the first Ranger.
   - At 60 seconds, rescue a fleeing enemy.
   - At 90 seconds, upgrade a tower.
   - At two minutes, use Frost or Flame alongside the Ranger.
   - At three minutes, defeat a 400-HP mini-boss.
   - Reward a guaranteed useful Rare item and 600 gold.
   - Guide the player through equipping that item and hatching their first pet.

   Enable hold-to-attack on phone and controller.

   By minute five, the child should understand towers, heroes, abilities, loot and pets, and have a visible reason to start their second run.

3. Redesign the economy and wave structure around meaningful decisions.

   Add a defensive economy tower costing 100 mana and two build points.

   Proposed income:

   - Level 1: 25 mana per completed wave.
   - Level 2: 50 mana, upgrade costs 90.
   - Level 3: 85 mana, upgrade costs 180.
   - Maximum two per team.

   This creates an early investment decision with a four-wave initial payback period.

   Also:

   - Reduce regular breaks from 20 to 10 seconds.
   - Introduce a meaningful new threat every two waves.
   - Add preview icons for the next wave's enemy types.
   - Add a mini-boss at wave five.
   - Give teams one emergency reinforcement per run that restores 20 portal health.

   Keep standard campaigns around 8–12 minutes and include at least two maps with simultaneous attack routes.

4. Make hero actions and co-op essential throughout ordinary waves.

   Give every hero a tower interaction:

   - Swordmaster: enemies hit by Whirlwind take 20% increased tower damage for five seconds.
   - Beast Hunter: mark one priority target for 30% increased tower damage for six seconds.
   - Rune Mage: frozen enemies explode for area damage when killed.
   - Engineer: retain Overclock and gain a limited emergency barricade repair ability.

   Add one optional hero objective in every second wave, such as intercepting a runner or breaking a shield generator.

   Increase team build capacity from 30 to 30/36/42/48 for one through four players. Split 60% of build mana equally into personal budgets and retain 40% for shared defenses.

   Require owner consent to sell another player's tower and majority agreement to skip waves.

   Make 1× and 2× equally playable by consistently scaling movement, cooldowns and boss response timings.

5. Make progression unlock strategies and remove purchased combat advantages.

   Prioritize the following:

   - Guarantee a first useful defender variant within two victories.
   - Add one named Legendary per missing map and difficulty, bringing the total from nine to fifteen.
   - Add signature weapons for the remaining two campaign bosses.
   - Add mastery milestones at 100, 500 and 2,500 kills.
   - Introduce four selectable high-difficulty modifiers affecting enemy behavior, placement or available tower types.
   - Offer one weekly challenge with normalized gear and pet power.

   Make combat pet eggs earnable through gameplay currencies. Sell companion appearances, themed gear, tower cosmetics and other cosmetic rewards for Robux.

   The long-term incentive should be discovering and mastering new strategies as the collection grows.


E. ONE-LINE VERDICT

Heroes Tower Defense has the foundations of a very good action tower defense game, but its tower strategy is too shallow to sustain the enormous progression system built around it.

- Core loop depth: 6/10
- First 10 minutes: 5/10
- Long-term pull: 7/10
- Co-op: 5/10