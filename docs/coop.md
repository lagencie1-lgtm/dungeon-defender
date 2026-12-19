# Co-op structure (2026-12-18)

From the 2026-12-18 blind check, point 5: co-op had one shared mana pile, one shared 30 Build Points, and anyone could
sell anyone's defender. Now every player has a fair share of their own, like the big Roblox TD games (Tower Defense
Simulator and Tower Defense X give each player their own cash and their own towers).

## Rules
- **Own mana.** Player attribute `Mana`. You pay for what you build, upgrade or repair from your own mana.
- **Team payout.** Kill mana, the wave bonus and a pet's find are paid to the team. The team earns
  `1 + 0.35 x (players - 1)` times a solo run's mana. That is the same +35% per extra player that the monsters get in
  health (`Config.HealthPerExtraPlayer`). The payout is split evenly, so there's no kill stealing.
- **Start mana** is the same share, but never below 60% of solo: 200 solo, 135 each for 2 players, 120 each for 3 or 4.
- **Own Build Points.** Each player gets `BuildLimit x share`: 30 solo, and 21 / 17 / 16 each with 2 / 3 / 4 players.
  The team totals are 30 / 42 / 51 / 60.
- **Own defenders.** Only the builder can sell a defender or change its target. A teammate's defender shows
  "Name's defender" on the Sell button.
- **Chip in.** Anyone can upgrade (or repair) anyone's defender with their own mana. The upgrade button says
  "Chip in (X mana)", and the owner hears "Name upgraded your Ranger!". When it is sold, each payer gets their own part
  back. The owner's Sell button shows only the owner's part (`HelpSpent`).
- **Give mana.** With 2 or more players, a pill for each teammate sits beside the Ping button and shows their name and
  mana. Tap a pill once and it says "Give 50?". Tap it again within 3 s and 50 of your mana goes to them. Two taps, so
  a missed tap never costs mana.
- **Away.** After 120 s with no input and no moving, a player counts as away. Their share of the payout goes to the
  players who are playing until they are back, and their screen says so. A solo player is never away.
- **Leaving.** The leaver's defenders and Build Points go to the playing teammate with the most free Build Points. The
  leaver's mana is split between the rest, and everyone's Build Points share grows to the new team size.
- **Joining a run.** You start with the team's average mana and get your own Build Points share.

## Where
- `src/server/State.luau`: mana, Build Points, payouts, away, leaving, joining, the GiveMana remote.
  GameState `Gold`/`BuildUsed`/`BuildMax` stay as the team's totals, so tools and tests that read or set them keep
  working (setting `Gold` gives every player that much).
- `src/server/TowerService.luau`: ownership checks, `t.paid` per payer, the hand-over to an heir.
- `src/client/Hud.client.luau`: your own mana and Build Points, plus the Chip in and owner labels on the defender panel.
- `src/client/Team.client.luau`: the teammate pills and the "I'm playing" signal (`Remotes.Here`).
- `Config.Coop`: TeamExtra, MinStartShare, AwayAfter, Give.

## Still to check on the PC
A 2-player Studio test (Test > Clients and Servers, 2 players): build, chip in, sell, give, leave mid-run. Also a
phone pass for the pills beside Ping on the iPhone SE preset, and a controller check that the pills can be selected.

## Loadout defenders (2026-12-19)

- A Mana Well pays its owner's own mana after every wave (TowerService.PayWells); the wave line names each player's own wells. A Lucky Well's extra kill mana goes into the team's kill payout.
- A teammate can chip in on the levels of your defender, but the level 3 branch is its owner's choice.
- The Mana Well limit (Config.TowerLimit) and the loadout of five are per player.
