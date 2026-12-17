# Beast Hunter animation, round 3 (2026-12-13)

## What changed
- **The bow is in the left hand** (before: in the right hand, the same hand that should pull the string).
- **shoot:** the hunter turns side-on to its right so the bow arm leads. The bow is held out upright at the target.
  The right hand takes the string and pulls it to the cheek by 0.06 s, then lets go at 0.07 s.
  The string is drawn as a real line from both bow tips to the hand, with an arrow on it while drawn.
- **The hero turns to face its target** when it shoots (the server sends the target point with the press).
- **The arrow leaves from the bow** (Config `Shot.Origin`, measured: 2.4 studs forward, 0.7 left, 0.55 up from the root).
  Before, it left from the hero's middle.
- **cast (net):** the right hand swings back behind the head, then throws overhand with a step; the bow stays low.
- **raise (wolf call):** deeper crouch, then both arms high.
- Feet stay planted (own IK), and every move ends in the hunter's ready stance.
- Each hero can now have its own version of a shared move (`BeastHunter:cast`), so the Engineer and the mage keep theirs.

## Scores (Codex gpt-6.2-sol, medium, blind; 1-10, lowest of five)
| move | before | capture 1 | capture 2 | capture 3 = final |
|---|---|---|---|---|
| shoot | 2 | 3 | 3 | 4 |
| cast (net) | 2 | 3 | 3 | 3 |
| raise | 4 | 5 | 4 | 4 |

Blind A/B (order shuffled): the final beats before on all three moves, and beats capture 2 on all three.

## Measured (final/checks.txt)
| move | foot slide (limit 0.02) | other |
|---|---|---|
| shoot | 0.007 (before 0.587) | string hand on the string at full draw: 0.000 studs off (limit 0.25); the arrow leaves at 0.07 s |
| cast | 0.000 (before 0.291) | the throw lands at 0.07 s |
| raise | 0.000 (before 0.189) | |

## Still weak (the judge's top asks)
- shoot: the bow arm should be straighter at 0.03 s and the draw hand should recoil past the cheek after the release.
- cast: the throwing arm should rise higher behind the head in the wind-up.
- raise: the crouch should come earlier (0.03 s) so the call hits sooner.

## Files
- `before_after_phone.mp4`: before | now, game camera in real time and at quarter speed, then the 3/4 view.
- `compare_front_final.jpg`, `compare_game_final.jpg`: target | before | now per move.
- `scores.md`: every score and A/B with the reasons. `r1`-`r3`: each capture; `final` = r3.
