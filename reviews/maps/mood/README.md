# Each battle map's own light and mood (2026-12-16)

Lemp picked "light and mood for each map": a colour grade, fog, sky and sun angle per map, plus a few rare, small
things in the air. No Codex; judged blind on phone-size stills.

`before-after.jpg` shows every map before (live v91) and after, wide view and play camera.

## What each map is now (numbers in `src/shared/MapMood.luau`)
| Map | Mood | In the air |
|---|---|---|
| Cursed Forest | golden late afternoon, violet in the haze (kept, a touch clearer) | fireflies: about 8 in view, 0.4 studs |
| Magma Fortress | deep orange-red ember dusk (old light kept, 3% brighter) | embers rising, about 8 in view |
| Crystal Caves | moon-blue and violet, deeper haze so the far crystals step back | lilac glints |
| Stormspire Cliffs | overcast: cloud cover, soft cold light from the other side of the sky, blue-grey haze, warm lane lamps | mist wisps and thin rain (about 10 streaks in view) |
| Sunken Crypt | cold sea-green shade and haze, pale sand road | pale dust sinking slowly |

## How it is measured
`python scripts/map_tour.py <take> --mood --front` films the take (HUD off; views hero, vista, vista2, wide, three
lane views). `python scripts/map_mood.py measure <take> moodA` checks three rules; `sheets` lays out the judge sheets.

| Rule | Before | After (take mood8) |
|---|---|---|
| No map darker than before (brightness 0-255, lane views) | 98 / 74 / 102 / 73 / 112 | 102 / 76 / 99 / 92 / 109 |
| No two maps share more than 40% of their colours | forest-cliffs 45%, caves-crypt 26% | forest-cliffs 38%, caves-crypt 10% |
| Under 2% blown-out pixels | max 0.25% | max 0.14% |

## Blind judges (fresh agents, harsh frame, six aspects, 1-10; the weakest aspect is the grade)
| Round | What they saw | Result |
|---|---|---|
| 1 | old and new unlabelled (take mood3) | new 5-6 on every map, old 2 on every map (no air at all) |
| 2 | new only (mood5) | 5 / 5 / 5 / 5 / 4; crypt "the caves recoloured", blue sky over rain, fortress all one red |
| 3 | old and new unlabelled (mood7) | new 6 / 5 / 5 / 6 / 6, old 5 / 6 / 4 / 4 / 4 (forest / fortress / caves / cliffs / crypt); old fortress light better |

After round 3 the fortress went back to its old light (embers kept), the cliffs' haze was thinned over the field and
the crypt's lane lamps went warm (take mood8, not judged again).

**Not at 9/10.** The same three things held the grade in every round, and light cannot fix them:
1. the skies (the forest's flat violet, no overcast painting for the cliffs, crude fortress silhouettes);
2. the caves and the crypt have no wall or ceiling behind the field: a flat dark band with crystals;
3. maps 4 and 5 are built from the forest's and the caves' kits: light separates the mood, not the place.

## Tried and dropped
- Forest sun lower for long shadows (round 6): brightness 101 -> 81, and 58% of its colours shared with the cliffs.
- Fortress lifted to brightness 87-96 with plum shade (rounds 5-7): two judges called it a pink wash.
- Air specks at 0.3 studs: nobody could find them on a phone still. Now 0.4-0.45, soft-edged.
- Rain at 11 streaks in the whole field: invisible. Now about 64 alive, about 10 in view.
