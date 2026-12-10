# Trading, the Collection Book and the Trading Plaza (2026-12-10)

Lemp: "a huge trading plaza", "a big collectible catalogue kinda like pokemon with ultra rares and make everything
tradeable". Card: the Plaza is its own place AND players can trade in any server.

## What a child sees
- **Trade** button (side menu): everyone in this server with an "Ask to trade" button, the last 20 trades, and a
  "Trading Plaza" button (hidden until `Config.PlazaPlaceId` is set).
- **Trade window**: your things on the left (tap to put in), what you give and what they give on the right, a fairness
  line ("Looks fair" / "You give a lot more"), Ready. Then a **last look** screen in words; Confirm unlocks after 3 s.
- **Book** button: every creature (then defender units and named Legendaries) numbered `#001...`, four forms each
  (Normal, Golden, Rainbow, Starlit), unfound ones as dark shapes. Top line = the next reward or Claim.
- **Starlit**: 1 in 400 on every hatch, written on every egg. Looks only (faint pale-blue motes), never stronger,
  never fused, recycles for 40x Dust.

## Rules with numbers (`src/shared/Trade.luau`, `src/shared/Collection.luau`)
| Rule | Number |
|---|---|
| Things per side | 9 |
| Ready greyed after any change | 3 s |
| Last look before Confirm | 3 s |
| Trade unlock | 1 map win |
| Trades per hour | 40 |
| Request expires | 20 s, 5 s between asks |
| Starlit chance | 1/400 (`Config.StarlitChance`) |
| Book milestones | 5, 10, 20, 30, 45, 60 stamps |

Never tradeable: gems, gold, scrap, dust, game passes, heroes, towers, free looks, Found looks, pass-granted looks
(VIP cape, Starter Pack cape). Team pets, worn gear and squad units must be taken off first.

## Why it can't duplicate items
1. **Session-locked saves** (`DataService`): `UpdateAsync` with `data.Lock = { Server, At }`. Another server waits up
   to 32 s for the lock, kicks the player rather than load a copy, and takes over a lock older than 300 s.
2. **Ledger** (`TradeService`, DataStore `Trades_v1`, key `pending_<userId>`): the trade is written for both players
   before anything moves. Both saves then change in one step and are saved at once. A player whose save missed the
   trade replays their side on the next join; `AppliedTrades` stops a double replay.
3. Roblox rules: `PolicyService.IsPaidItemTradingAllowed` per player (off where not allowed, or when the policy
   can't be read on a live server). No trading for Robux or anything outside the game.

## Still to do
- The Plaza place exists (96475754054201, made in Studio Asset Manager); publish.ps1 now publishes to both places. Max Players 24 is set by Lemp in Creator Hub.
- Plaza art (stalls, a fountain, trade booths) with the Tripo + Codex workflow; for now the Plaza runs the Keep hub
  and its map pads send you back to the game.
- Painted icons `trade` and `book` (drawn stand-ins now).
- New creatures for the book: append to `Config.Pets` and the END of `Collection.CreatureOrder`.
- Units (summon thread) and named Legendaries (PR #22) join the book by themselves once merged.
