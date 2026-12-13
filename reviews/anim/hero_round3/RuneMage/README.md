# Rune Mage animation, round 3 (2026-12-13)

## What changed
- **The staff stands upright in the fist** (before: it ran along the forearm with its head pointing back at the mage).
- **cast (bolt):** a step in, and the staff tips forward like a lowered lance until its glowing head points at the
  target (arm IK). The left palm pushes beside it. The staff head is where the bolt now starts
  (Config `Bolt.Origin`, measured: 5.8 studs forward, 0.3 right, 1.3 up from the root). Before, the bolt started
  beside the mage's head.
- **The hero turns to face its target** when it casts (the server sends the target point with the press).
- **castLeft:** close to the old one (three blind A/Bs preferred it over a straight-ahead push), now with the hit at
  0.07 s instead of 0.09 s, a deeper step and the staff held upright.
- **raise (Frost Nova):** a deep crouch with the staff low, then the staff high over the head, still upright.
  Before, raising the arm turned the staff's head down.
- **slam (Meteor):** both hands on the staff over the head, then its foot driven down in front with a deep bend. This
  is a big finisher: it lands at 0.22 s, as before (the meteor falls later anyway).
- Feet stay planted (own IK), and every move ends in the mage's ready stance.
- The mage has its own raise and slam now (`RuneMage:raise`), so the Engineer keeps the old ones.

## Scores (Codex gpt-6.2-sol, medium, blind; 1-10, lowest of five)
| move | before | capture 1 | capture 2 | capture 3 | capture 4 = final |
|---|---|---|---|---|---|
| cast | 2 | 4 | 4 | 4 | 4 |
| castLeft | 3 | 3 | 3 | 3 | 3 |
| raise | 4 | 3 | 3 | 4 | 4 |
| slam | 3 | 3 | 4 | 4 | 4 |

Blind A/B (order shuffled): the final beats capture 3 on all four moves. Against before it wins cast, raise and slam.
castLeft still loses to before by a little.

## Measured (final/checks.txt)
| move | foot slide (limit 0.02) | other |
|---|---|---|
| cast | 0.004 (before 0.266) | staff head at the hit: 5.9 forward, 0.3 right (before 0.6 forward, pointing up) |
| castLeft | 0.000 (before 0.204) | hit at 0.07 s |
| raise | 0.001 (before 0.093) | |
| slam | 0.001 (before 0.156) | hit at 0.22 s (big finisher) |

## Still weak (the judge's top asks)
- castLeft: the casting hand should come further forward and the staff should swing back low behind the hip.
- cast: more hip turn in the wind-up.
- raise and slam: the crouch / lift should come earlier (0.03 s).

## Files
- `before_after_phone.mp4`: before | now, game camera in real time and at quarter speed, then the 3/4 view.
- `compare_front_final.jpg`, `compare_game_final.jpg`: target | before | now per move.
- `scores.md`: every score and A/B with the reasons. `r1`-`r4`: each capture; `final` = r4.
