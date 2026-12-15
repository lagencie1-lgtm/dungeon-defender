# Hero animation round 5: step into the strike (2026-12-13)

Lemp's pick: "A: Step into the strike". The feet code can now take a keyed step: a foot lifts, travels, lands, holds
still, and steps back home before the move ends. The other foot can turn its heel on the spot. Then the five
keyframed clips (sword combo, mage bolt, hunter shot) were re-keyed with a step.

## How the step works (src/client/HeroAnim.client.luau)

- A clip can key `LStep` / `RStep`: { t, forward, right, up } in studs from where the foot was planted, along the
  way the hero faced when it planted. It can also key `LPivot` / `RPivot`: { t, degrees }, a heel turning on the spot.
- The foot only moves while it is in the air. Each step lifts first, then travels, then hovers and sets down, so it
  never slides along the ground. The heel turns about the sole point under the foot, so it doesn't slide either.
- The step ends back home by the end of the move, and the next move starts its step from wherever the foot is. A move
  without a step walks a foot that was left out back home with a small lift (0.14 s).
- The hips stay forward and low while the front foot is out. Pulling them back early stretched the leg past its
  reach and the foot slid.
- New checks:
  - The film's foot-slide check counts only the movement of a foot that is on the ground.
  - The autotest checks that a step stays short (forward at most 1.5, side 0.8, lift 0.5 studs) and comes home before
    the move ends.

## The steps

| move | step | other foot |
|---|---|---|
| slashRight | left foot 0.75 forward | right heel turns 28° |
| slashLeft | right foot 0.6 forward, 0.4 out to the right, under the backhand | left heel turns 25° |
| chop | left foot 0.95 forward, lifted 0.3 | right heel turns 12° |
| mage bolt | left foot 0.72 forward | right heel turns 15° |
| hunter shot | left foot 0.25 toward the target | - |

## Results (Codex judge, blind, 1-10; "lowest" = the weakest of five points)

| move | round 4 | now | blind A/B now vs round 4 |
|---|---|---|---|
| Sword slashRight | 4 | 4-5 | now wins all five points |
| Sword slashLeft | 4 | 4 | now wins all five points |
| Sword chop | 4 | 4-5 | now wins (4 of 5 points) |
| Mage bolt | 4 | 5 | now wins |
| Hunter shot | 4 | 4 | now wins |

The scores of one version vary by about 1 point between judge runs, so the side-by-side picks are the firmer
result. Every stepped move beats round 4 there. The judge's next asks:
- the chop: the off hand on the hilt all the way and a higher wind-up;
- slashLeft: more weight (deeper bend over the stepping knee).

Checks of the final films:
- foot slide 0.012 / 0.019 / 0.000 (sword), 0.009 (bolt) and 0.007 (shot), limit 0.02;
- contact at 0.058, 0.050 and 0.100 s;
- the bow string is on the hand at full draw (0.000).

## Files

- `<Hero>/before_after_phone.mp4`: left = round 4, right = now. The game camera in real time, then at quarter
  speed, then the 3/4 view.
- `<Hero>/compare_*_final.jpg`: target poses, round 4, now.
- `<Hero>/final/`: the final films and numbers (sword = r3, mage = r2, hunter = r1). `scores.md`: every judge and A/B.
