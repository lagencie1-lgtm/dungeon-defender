# Where the game's sound effects come from

Every file in `src/` is public domain: **CC0 1.0** (no credit needed, any use, commercial included). Credit is kind,
so the authors are listed. Files are named `<pack>__<original name>.ogg` (wav originals re-encoded to ogg).
They were taken from GitHub mirrors (the session could not reach the original sites); each pack's licence was read in
the mirror's copy of the pack's own licence file.

| Pack prefix | Pack | Author | Original page | Mirror used |
|---|---|---|---|---|
| kenney-interface | Interface Sounds | Kenney | kenney.nl/assets/interface-sounds | github.com/Mcamento8/open-game-sfx-index |
| kenney-ui | UI Audio | Kenney | kenney.nl/assets/ui-audio | github.com/Mcamento8/open-game-sfx-index |
| kenney-rpg | RPG Audio | Kenney | kenney.nl/assets/rpg-audio | github.com/Mcamento8/open-game-sfx-index |
| kenney-impact | Impact Sounds | Kenney | kenney.nl/assets/impact-sounds | github.com/Boyquotes/kenney-impact-sounds-for-godot |
| kenney-digital | Digital Audio | Kenney | kenney.nl/assets/digital-audio | github.com/Mcamento8/open-game-sfx-index |
| kenney-scifi | Sci-fi Sounds | Kenney | kenney.nl/assets/sci-fi-sounds | github.com/Mcamento8/open-game-sfx-index |
| kenney-jingles | Music Jingles | Kenney | kenney.nl/assets/music-jingles | github.com/Mcamento8/open-game-sfx-index |
| artisticdude-rpg | RPG Sound Pack | artisticdude | opengameart.org/content/rpg-sound-pack | github.com/Mcamento8/open-game-sfx-index |
| ogrebane-battle | Battle Sound Effects | Ogrebane | opengameart.org/content/battle-sound-effects | github.com/Mcamento8/open-game-sfx-index |
| wobbleboxx-levelup | Level up, power up, coin get | wobbleboxx | opengameart.org/content/level-up-power-up-coin-get-13-sounds | github.com/Mcamento8/open-game-sfx-index |
| rubberduck-rpg | 80 CC0 RPG SFX | rubberduck | opengameart.org (rubberduck) | github.com/Robj1925/free-sfx-library (lavender-cc0-sounds) |
| rubberduck-creature, rubberduck-creature2 | 80 CC0 creature SFX (1 and 2) | rubberduck | opengameart.org (rubberduck) | same |
| rubberduck-bang | 25 CC0 bang / firework SFX | rubberduck | opengameart.org (rubberduck) | same |
| rubberduck-hit | 75 CC0 breaking / falling / hit SFX | rubberduck | opengameart.org (rubberduck) | same |
| rubberduck-woodmetal | 100 CC0 metal and wood SFX | rubberduck | opengameart.org (rubberduck) | same |
| rubberduck-sfx, rubberduck-sfx2 | 100 CC0 SFX (1 and 2) | rubberduck | opengameart.org (rubberduck) | same |
| burnes-wooshes | Micro Pack: Organic Wooshes | Ben Burnes / NazdyNate | gumroad.com/ben_burnes | same |

`art/sounds/sfx.py` cuts, filters and levels them; `art/sounds/<slot>.ogg` are the picked results that get uploaded.
