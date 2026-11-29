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
| ballista 2 | bowW: 25.2 (10%) | - | ok |
| ballista 3 | bowW-1: 32.0 (6%), bowW1: 32.0 (6%) | bowW-1/bowW1: 1.0 | FAIL: bowW-1/bowW1 gap 1.0 px (needs 4) |
| storm 1 | rune: 5.6 (60%) | - | FAIL: rune 5.6 px across (needs 12) |
| storm 2 | rune: 7.2 (56%) | - | FAIL: rune 7.2 px across (needs 12) |
| storm 3 | orb: 59.9 (1%), rune: 6.4 (75%) | orb/rune: 68.9 | FAIL: rune 6.4 px across (needs 12) |
| flame 1 | barrel: 68.0 (3%) | - | ok |
| flame 2 | barrel: 63.5 (22%) | - | ok |
| flame 3 | barrel-1: 56.7 (3%), barrel1: 58.7 (7%) | barrel-1/barrel1: 1.0 | FAIL: barrel-1/barrel1 gap 1.0 px (needs 4) |
| frost 1 | crystals: 46.4 (7%) | - | ok |
| frost 2 | crystals: 84.7 (8%), gem: 14.0 (1%) | crystals/gem: 1.0 | FAIL: crystals/gem gap 1.0 px (needs 4) |
| frost 3 | crystals: 74.4 (2%), gem: 15.2 (5%) | crystals/gem: 1.0 | FAIL: crystals/gem gap 1.0 px (needs 4) |
