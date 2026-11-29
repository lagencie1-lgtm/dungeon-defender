# Defining features at the run camera

scripts/feature_measure.py: each level built and drawn flat from the run camera (32 degrees down, 20.5 studs,
70 degree view, 1280 x 720) at 8 turns; across is the 4th best turn (reads from half the directions), gaps the median. Gate: every group at least 12 px across,
every gap between groups at least 4 px. Ranger's group is its roof (its archers are added in the game).

| level | group: px across (share hidden) | gaps px | result |
|---|---|---|---|
| ranger 1 | roof: 110.4 (2%) | - | ok |
| ranger 2 | roof: 141.5 (1%) | - | ok |
| ranger 3 | roof: 128.0 (2%) | - | ok |
| ballista 1 | bowW: 28.0 (11%) | - | ok |
| ballista 2 | bowW: 30.0 (9%) | - | ok |
| ballista 3 | bowW-1: 32.0 (6%), bowW1: 32.0 (6%) | bowW-1/bowW1: 1.0 | FAIL: bowW-1/bowW1 gap 1.0 px (needs 4) |
| storm 1 | rune: 5.6 (60%) | - | FAIL: rune 5.6 px across (needs 12) |
| storm 2 | rune: 17.2 (70%) | - | ok |
| storm 3 | orb: 59.9 (1%), rune: 6.4 (75%) | orb/rune: 68.9 | FAIL: rune 6.4 px across (needs 12) |
| flame 1 | barrel: 68.0 (3%) | - | ok |
| flame 2 | barrel: 63.5 (22%) | - | ok |
| flame 3 | barrel-1: 61.1 (5%), barrel1: 60.7 (8%) | barrel-1/barrel1: 7.0 | ok |
| frost 1 | crystals: 46.4 (7%) | - | ok |
| frost 2 | crystals: 84.7 (8%) | - | ok |
| frost 3 | crystals: 74.4 (2%), diamond: 15.2 (8%) | crystals/diamond: 1.0 | FAIL: crystals/diamond gap 1.0 px (needs 4) |

## Cold name test

Only the fifteen shuffled phone cut-outs (name labels removed) and the five tower names, no paintings;
at the phone's size and at half size. Targets: 90% right tower, 80% right tower and level.

| film, model | phone size: tower / level | half size: tower / level |
|---|---|---|
| rules_we4 gpt-6-astra | 100% / 100% | 100% / 87% |
| rules_we4 gpt-6.1-terra | 100% / 100% | 100% / 73% |
| rules_wh1 gpt-6.1-terra | 100% / 100% | 100% / 100% |
| rules_wi2 gpt-6-astra | 100% / 87% | 100% / 100% |
| rules_wi2 gpt-6.1-terra | 100% / 87% | 87% / 60% |
| rules_wk1 gpt-6.1-terra | 100% / 87% | 100% / 100% |
| rules_wk1 gpt-6.1-terra (mean of 3 runs) | 100% / 91% | 100% / 96% |
