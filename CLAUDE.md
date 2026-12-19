# Heroes Tower Defense (Roblox) — notes for every session

The owner (Lemp) is a Roblox beginner: explain in plain words, hand over playable builds with a short summary,
and batch taste calls as 2-3 options with your pick.

## Rule 1. Mobile optimization first

Start every improvement cycle with the published phone experience. Walk from the Outpost spawn to the portal, start a run, place a Ranger, select it, upgrade it and sell it. Check every action label, even while the art is loading. Record the first missed tap, invisible defender or unreadable action and fix it before decorative work. Repeat the same route on PC with a mouse.
For hub changes, compare the spawn view, campfire crossing and portal approach at player height. Use `python scripts/video_review.py 25 --player` to review a live PC game-window recording with Gemini and compare the same views after each change. Record device, build and observed failures. A 9/10 rating requires a real phone pass and visible evidence for the score.

## The quality bar: 6A (always)
Read and follow the 6A guides before any game, art, UI, effect, audio, map or monetization work:
- `docs/6A/6A-principles.md` — the 25 principles (short, read first)
- `docs/6A/6A.md` — numbers and cases from five Roblox games
- `docs/6A/6A-roblox-world-and-art.md` — Roblox worlds, models as code, animation, engine facts

The rules that matter most for this game:
- Judge as a 9-13 year old on a phone, in the first 10 minutes. The weakest visible part sets the grade.
- Restraint: effects rare, small (about half the first instinct), short, away from where the player aims.
  Camera shake only on real impacts. If you can name the effect, it is too strong.
- No emoji or symbol glyphs as icons. One painted art set in one style (see `art/STYLE.md`).
- Motion with springs or `1 - exp(-k*dt)`, never linear tweens or per-frame lerp. UI 90-160 ms, reveals 280-450 ms.
- Hits: short hit-stop, knockback that really moves the target. Bosses never go quiet (telegraphed, chained attacks).
- Rewards fly to the counter they are counted in; each payout shown once; one banner at a time; nothing over the hero.
- Always show a visible next goal.
- Money: no countdowns or false scarcity, kid prices, a free path to everything. Paid random items are allowed
  (Lemp 2026-12-10) only with the exact odds of the next roll on screen, a visible pity count, duplicates never wasted,
  no paid luck boosts, and PolicyService region gating (ArePaidRandomItemsRestricted players get the free path only).
- Turn every complaint from the owner into a rule with a number that a tool checks.

## How we build
- Code: Luau in `src/` synced with Rojo (`tools/rojo.exe serve`). Settings in `src/shared/Config.luau`,
  shop and Robux items in `src/shared/Store.luau`, art asset ids in `src/shared/Art.luau`.
- Test before every publish: `bash scripts/autotest.sh` (plays the game in Studio by itself, prints errors).
- Publish: `powershell -ExecutionPolicy Bypass -File scripts/publish.ps1` (Open Cloud). Never publish from Studio.
- Codex: graphical checks (every judge that looks at pictures) run on gpt-6.3-astra, everything else (paintings,
  views, text checks) on gpt-6.2-sol, both at medium effort (Lemp 2026-12-19). Set once in art/tripo/pipeline.py
  (MODELS and JUDGE_MODEL; by hand with CODEX_MODEL, CODEX_JUDGE_MODEL, CODEX_EFFORT). Every log names the model.
- Art: painted images with Codex (owner's ChatGPT Pro login), 3D models as Blender Python scripts in `art/blender/`
  (see `art/README.md`). Upload with `scripts/upload_art.py`.
- Tripo: second account first, on its web credits: the MCP server `tripo2` (same Tripo MCP URL, logged in as
  account 2 via /mcp). Use `tripo2` for every job until it runs out of credits, then the MCP server `tripo` (account 1).
  The REST API key in secrets/tripo2/ spends a separate API wallet (0 credits): don't use it. log.md names the account.
