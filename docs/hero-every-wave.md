# The hero matters every wave (2026-12-18)

From the blind check (Claude vs Codex, 2026-12-18): point 7, "the hero's normal waves are flat" (same three buttons
from wave 1 to 10, 120-170 taps a minute, only bosses ask more), and the confirmed bug that 2x speed makes the hero
weaker. What this build changes, with the numbers (all in `src/shared/Config.luau`):

## 1. Speed button: the hero speeds up with the fight (`Config.HeroSpeedUp`)
- Hero cooldowns run on game time: at 2x a cooldown is half as long in real seconds, at 3x a third
  (`HeroService` `ready()`; the real length is written to `<ReadyAt>Span` for the button shade and the move clips).
- The hero walks `1 + (speed - 1) x 0.5` faster: 30 at 2x, 40 at 3x (a full 2x/3x walk overshoots on a thumbstick).
- Move clips play up to 2x faster when the cooldown is shorter than usual, so a new press doesn't cut a swing in half.
- The first-wave rescue works out its catch ring in real seconds (it mixed game and real time before).

## 2. Hold to attack (touch, mouse, F, RT)
- The press attacks on the press frame; holding keeps attacking the moment the cooldown ends (after 0.22 s).
  A short tap stays one attack.

## 3. Goblin Captain: a hero job in every normal wave (`Config.Captain`)
- From wave 2, every wave without a boss: one Captain, 5 s into the wave, marked with a gold diamond.
- Body: the map's heaviest normal monster (Forest: Absolute Unit), 220 health x the wave's health growth and difficulty.
- Defenders only do 30% of their damage to it; a hero, the hero's pet and the Engineer's turret do full damage.
- Beaten: +30 mana, and every hero who hit it gets a boon pick. Leaked: 6 portal health.
- Not in Hands Off (the hero can't attack), Boss Rush or the raid.

## 4. Boons: the hero grows during a run (`Config.Boons`, `BoonService`, `Boons.client.luau`)
- Two cards in the next break (never during a wave), tap one; controller: highlight on the cards, A picks,
  B puts them away until the next break. An unpicked pick waits. All boons end with the run.
- Sharp Edge +20% hero damage; Quick Hands -12% cooldowns; Rally: defenders within 20 studs of you shoot 15% faster;
  Captain Hunter +40% vs Captains and bosses; Bounty +3 mana per monster the hero finishes. Max 3 stacks each.
- About 7 Captains in a 10-wave Campaign, so a run ends with about 7 boons.

## Checks
- Autotest steps "hero keeps up at 2x" and "goblin captain and boons" (test/server/AutoTest.server.luau).
- Still to do on the PC: autotest, gamepad and mobile test builds, and a real phone run (6A rule 1).
