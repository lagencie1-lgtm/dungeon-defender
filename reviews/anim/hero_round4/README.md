# Hero animation round 4: keyframed clips (2026-12-13)

Lemp's pick: "A: Keyframed clips for top moves". The sword combo (slashRight, slashLeft, chop), the Rune Mage bolt
(cast) and the Beast Hunter shot (shoot) are now real keyframed clips: every joint has its own keys and times. The
code still plants the feet, points the staff and bow, and pulls the bow string to the real hand.

No animation was uploaded. The clips are baked into game data (`src/shared/HeroClips.luau`), and HeroAnim plays
them like the old clips. The source of the keys is `scripts/hero_clips.py`. Change it there, then run
`python scripts/hero_clips.py export`.

## How the clips are keyed

- The hips lead and the chest follows a frame later, then the shoulder, elbow and wrist (overlap).
- The wind-up is held as an extreme for a frame.
- The strike lands at ContactAt: 0.07 s for the slashes, bolt and shot, 0.10 s for the chop.
- The follow-through drifts on, and the recovery overshoots a little and settles.
- Curves are smooth (Hermite) between keys. A key marked `flat` is an extreme that the curve stops at.

## Results (Codex judge, blind, 1-10; "lowest" = the weakest of five points)

| move | before (round 2/3) | now | blind A/B now vs before |
|---|---|---|---|
| Sword slashRight | 3 | 4 | now wins |
| Sword slashLeft | 4 | 4 | now wins |
| Sword chop | 4 | 4 | now wins |
| Mage bolt (cast) | 4 | 4 (readability 6) | now wins on all five points |
| Hunter shot (shoot) | 4 | 4 (settle 6) | now wins on 4 of 5 points |

Every keyed move beats the current one in a blind side-by-side. The lowest single score is still about 4/10. What
the judge asks for next is mostly bigger body work: a deeper knee bend and a step into the strike. The planted-feet
code holds the feet still, so it can't step yet.

## What changed besides the keys

- The bolt now starts at the staff head (Config `Bolt.Origin` Right 1.8, Up 1.4). The keyed bolt holds the staff
  further to the right at the release (staff tip at forward 6.0, right 1.8).
- The hunter's string hand: the draw window first ended at 0.10 s, which let go of the string mid-draw (0.94 studs
  off at full draw). It now holds to 0.13 s (0.000 off, the check passes).
- The chop: a deeper lunge in round 4.2 lost its blind A/B, so the chop keeps its round 4.1 keys.

## Files

- `<Hero>/before_after_phone.mp4`: left = before, right = now. The game camera in real time, then at quarter speed,
  then the 3/4 view (`scripts/before_after.py`).
- `<Hero>/compare_*_final.jpg`: target poses, before, now.
- `<Hero>/final/`: the films, strips, checks and numbers of the final version. `r1`, `r2`: the tries.
- `<Hero>/scores.md`: every judge and A/B, with the fixes the judge asked for.
- `rig_<Hero>/numbers.txt`: the rig dump (joints and parts) used to key the clips and draw previews
  (`scripts/clip_preview.py`).

Checks: feet slide at most 0.018 studs (limit 0.02). Contact is at 0.058, 0.050 and 0.100 s. The string hand is
0.000 studs off at full draw. The full autotest passes the hero moves check (joint limits, short way, contact time).
The only failure is the gamepad check for 8 px HUD labels, which was already failing before this round.
