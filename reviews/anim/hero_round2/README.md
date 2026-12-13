# Hero animation, round 2: the sword chop (2026-12-13)

Lemp's pick: the chop may land at 0.10 s instead of 0.07 s, so it gets a real overhead wind-up.

## What changed
- **chop:** the sword goes up over the head first (0.06 s), then down in a deep lunge over the front foot (0.095 s).
  The left hand holds the handle below the right fist all the way through (two-handed grip).
  The hips move over the front foot (weight shift). The feet stay planted.
- **slashLeft:** the arm comes further forward at the hit and the lunge is a little deeper (won its blind A/B).
- **slashRight:** unchanged from round 1. Two tries to change it lost their blind A/B, so I put it back.
- Test tools: a grab that comes out black or from a minimised window is now taken again (half of one capture came out black).

## Rounds (Codex gpt-6.2-sol, medium, blind)
| capture | what I tried | result |
|---|---|---|
| r1 | the new chop | won every A/B against round 1 and against before |
| r2 | hands bent back over the head, deeper lunges | backhand better; slashRight and chop worse |
| r3 | r2's backhand, faster chop contact (0.09 s) | chop worse again: the wind-up needs its time |
| r4 = final | r1's chop and slashRight + r2's backhand | below |

Scores (1-10, the lowest of five counts):

| move | before | round 1 | round 2 final |
|---|---|---|---|
| slashRight | 4 | 4 | 3 (unchanged code: the judge varies 3-4) |
| slashLeft | 3 | 4 | 4 |
| chop | 3 | 3 | 4 |

Blind A/B of the final (order shuffled):
- against round 1: chop and slashLeft better, slashRight worse (same code as round 1, so this is the judge's noise).
- against before: chop and slashLeft better, slashRight worse. In capture 1 the same slashRight won. The judge is unsure about it.

## Measured (checks.txt)
| move | foot slide (limit 0.02) | contact (limit) |
|---|---|---|
| slashRight | 0.006 | 0.050 s (0.07) |
| slashLeft | 0.000 | 0.042 s (0.07) |
| chop | 0.000 | 0.100 s (0.10, Lemp's exception) |

## Still weak (the judge's top asks)
- The lunge reads as a pivot more than a step on the phone camera (all three moves).
- slashRight's wind-up: the hilt should sit higher, beside the ear.
- The chop's wind-up: the left hand should be clearly on the handle above the head.
- Nothing scores above 6: a 9 will need real keyframed clips, not only code poses.

## Files
- `before_after_phone.mp4`: before | round 1 | now, game camera in real time and at quarter speed, then the 3/4 view.
- `compare_front_final.jpg`, `compare_game_final.jpg`: target | before | now per move.
- `scores.md`: every judge score and A/B with the reasons. `r1`-`r4`: each capture; `final` = r4.
