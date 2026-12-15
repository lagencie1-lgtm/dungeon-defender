# Hero animation, pose-match loop, round 1: Swordmaster sword combo (2026-12-13)

Workflow A (Lemp's pick): Codex paints the target key poses, Studio renders the move, Codex judges blind, I tune the numbers in `src/shared/HeroMoves.luau`.

**Tools**
- `scripts/hero_pose.py <out>` plays the combo in Studio (`test/heropose`). The animation clock is stepped by hand, so every 1/30 s is held still and photographed.
- The view is an emulated iPhone 13 in landscape (749x388 points of game view). A capture comes out at 605x279 px.
- Each move is filmed from the game's own camera and from a 3/4 front view. The script also measures foot slide, contact time and the sword tip's path.
- `scripts/hero_anim_round.py` paints the targets, scores the moves, runs the blind A/B and makes the sheets. Codex is gpt-6.2-sol at medium effort.

**Files**
- Targets: `target_<move>.png`.
- Strips for each capture: `<capture>/strip_<front|game>_<move>.png`.
- Target | before | now: `compare_front_final.jpg` and `compare_game_final.jpg`.
- Phone clip: `before_after_phone.mp4`. It shows the game camera in real time, then at quarter speed, then the 3/4 view in real time and at quarter speed. Before is on the left, now on the right.
- Every score and every fix the judge asked for: `scores.md`.

## Scores (blind, 1-10, lowest of readability / weight / arc / settle / match)

| capture | slashRight | slashLeft | chop |
|---|---|---|---|
| before (main) | 4 | 3 | 3 |
| round 1 | 4 | 4 | 3 |
| round 2 | 4 | 4 | 3 |
| round 3 | 4 | 4 | 4 |
| round 4 | 4 | 4 | 3 |
| round 5 | 4 | 3 | 3 |
| round 6 | 4 | 4 | 3 |
| final (round 6 poses, round 5 step) | 4 | 4 | 3 |

Blind A/B, final against before (the order was shuffled):
- **slashRight:** final better on all 5 points.
- **slashLeft:** final better on all 5 points.
- **chop:** before better on all 5 points.

No move reached 9. The single scores barely move from round to round (±1, which is judge noise). The A/B gives the clearer answer.

## Measured (`final/checks.txt`)

| move | foot slide (limit 0.02 studs) | contact (limit 0.07 s) |
|---|---|---|
| slashRight | 0.005 (before 0.367) | 0.050 |
| slashLeft | 0.003 (before 0.357) | 0.042 |
| chop | 0.000 (before 0.431) | 0.067 |

The autotest now also checks HeroMoves as numbers:
- joints within 110 degrees (shoulders within 180)
- every key turns the short way
- melee combo contact within 0.07 s

## What changed

- **Planted feet:** my own two-bone IK in HeroAnim.
  - When a move starts from standing, the left foot takes a short lifted step out into a wide stance. After that both feet stay put until the hero walks.
  - The hips stay at least 0.2 studs low, so the front leg can always reach its foot.
  - Spin and Leap opt out (`NoPlant`).
  - I did not try Roblox IKControl: the hand-solved legs already reach 0.000-0.005 studs.
- **Wrist joints** (RWrist/LWrist): without them the blade always stood at right angles to the forearm, so the target's angles could not be reached.
- **The combo:** new key poses from the targets, and each hit now ends in the guard stance with the sword upright. Before, it sank back to rest and then rose into the stance.
- **The chop** now makes contact at 0.07 s instead of 0.10 s. That follows the 6A rule.

## Still weak

1. **The chop.** Contact at 0.07 s leaves the overhead wind-up 1 frame, so it no longer reads as "big". The old chop took 0.10 s.
   - Option A: let the finisher make contact at 0.10 s (an exception to the 0.07 rule). This is my pick.
   - Option B: raise the sword already in slashLeft's recovery.
   - The left hand also does not reach the hilt.
2. **Weight stays at 4** in every round. The judge keeps asking for a deeper lunge onto the front foot. A bigger step (0.7 studs, round 6) lifted the foot again (0.04 studs).
3. **On the game camera the hero is about 60 px tall** on a 279 px phone view. Readability is capped there whatever the pose.
