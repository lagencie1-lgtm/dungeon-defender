"""The summoned units' own looks (shared/Units LookName; Lemp 2026-12-10, decision card "Big looks for top units"):
every Legendary and Mythic unit gets its own model of each of its defender's three level looks, named
"<level look>_<unit id lower case>" (tower_ranger_l2_volleyranger). Made like the themed tower skins (skins.py,
skin_game.py with SKIN_DIR=units): Codex repaints the live look's four-view sheet in the unit's theme, keeping its
silhouette, height, footing, archer window and weapon; Tripo HD v3.5 builds it from the four views (account tripo2
first); skin_game.py makes it game-ready (live height, moving part, muzzle).

One look language for the rarities, so a child reads the rank at phone size before the name:
  Legendary  warm polished GOLD trim and fittings, one strong warm accent colour of the unit's trick
  Mythic     rose-magenta (Items.Rarities Mythic) with white-gold trim and a few small pale star or rune marks
Each unit adds the one visible thing its trick is (Units.luau Text): a volley = many arrows, a phoenix = feathers ...

  SKIN_DIR=units python art/tripo/skins.py views <UnitId> [tower..]
  SKIN_DIR=units python art/tripo/skin_game.py <UnitId> [tower..]
"""

# unit id -> (its defender's level looks, the theme text for the repaint)
LEVELS = {
    "Ranger": ["tower_ranger_l1", "tower_ranger_l2", "tower_ranger_l3"],
    "FlameCannon": ["tower_flame_l1", "tower_flame_l2", "tower_flame_l3"],
    "FrostCrystal": ["tower_frost_l1", "tower_frost_l2", "tower_frost_l3"],
    "StormObelisk": ["tower_storm_l1", "tower_storm_l2", "tower_storm_l3"],
    "Ballista": ["tower_ballista_l1", "tower_ballista_l2", "tower_ballista_l3"],
    # (the wall's third level is a branch: Thornwall or Rootwall, both get the unit's look)
    "Barricade": ["tower_barricade_l1", "tower_barricade_l2", "tower_barricade_thorn", "tower_barricade_root"],
}

_LEGEND = ("a LEGENDARY version of the same tower: polished warm gold trim on its edges, rims, bands and fittings, "
           "richer and grander materials, clean and splendid, still the same friendly hand-painted tower; ")
_MYTHIC = ("a MYTHIC version of the same tower: deep rose-magenta and pink as its main accent colours with white-gold "
           "trim on its edges, rims and fittings, a few small pale glowing star or rune marks painted on (painted, no "
           "real glow effect), clean and splendid, still the same friendly hand-painted tower; ")

LOOKS = {
    "VolleyRanger": (_LEGEND + "the Volley Ranger, whose every arrow hits two goblins more: the roof tiles a rich sunset "
                     "orange with gold ridge caps and a gold finial, tall quivers packed with bundles of extra arrows "
                     "with orange fletching lashed to the outside of the posts and walls (never inside the open window "
                     "band), a carved gold crest of a bow with three arrows on the front wall below the lookout, warm "
                     "cream stone with a few gold-banded courses, two small orange-and-gold pennants on the roof"),
    "StarfallRanger": (_MYTHIC + "the Starfall Ranger, whose arrows jump from goblin to goblin like falling stars: the "
                       "roof tiles deep rose-magenta with white-gold ridge caps and a white-gold star finial, small pale "
                       "star marks on the roof and the stone, arrows with pale pink fletching in quivers on the posts, a "
                       "white-gold crest of a bow and a falling star on the front wall below the lookout, pale lilac-grey "
                       "stone"),
    "DragonmawCannon": (_LEGEND + "the Dragonmaw Cannon: the cannon's mouth shaped as a gold-rimmed dragon's open "
                        "jaw with short gold teeth, dark red-orange dragon-scale plates on the turret, gold bands, "
                        "warm dark basalt base with ember-orange cracks painted in"),
    "PhoenixCannon": (_MYTHIC + "the Phoenix Cannon: rose-magenta and flame-orange phoenix feathers fanned along the "
                      "turret's back and sides (hugging the turret), a white-gold phoenix head crest above the "
                      "barrel, white-gold bands on the barrel"),
    "BlizzardCrystal": (_LEGEND + "the Blizzard Crystal: the crystal a bright pale ice blue with frosted white tips, "
                        "the base of white snow-capped stone with gold bands and gold snowflake emblems, small "
                        "frost-white swirls painted on the stone"),
    "WinterHeart": (_MYTHIC + "the Winter Heart: the crystal a pale pink-violet ice heart shape with white-gold "
                    "filigree, the base pale lilac stone with white-gold bands and small snowflake-star marks"),
    "TempestObelisk": (_LEGEND + "the Tempest Obelisk: dark storm-grey stone with gold bands, gold zigzag lightning "
                       "inlays down the faces, the orb or tip a bright stormy teal with gold claws holding it"),
    "SkybreakerObelisk": (_MYTHIC + "the Skybreaker Obelisk: midnight-violet stone with white-gold bands and zigzag "
                          "inlays, small pale star marks, the orb or tip a bright pink-white with white-gold claws"),
    "PiercerBallista": (_LEGEND + "the Piercer Ballista: the bow arms and stock in dark polished wood with gold caps "
                        "and gold-tipped bolt racks, a long gold spearhead on the loaded bolt, warm stone or wood base "
                        "with gold bands"),
    "TitanBallista": (_MYTHIC + "the Titan Ballista: heavy rose-magenta painted armour plates on the stock and bow "
                      "arms with white-gold rims and rivets, a huge white-gold bolt head, small pale rune marks"),
    "IronoakWall": (_LEGEND + "the Ironoak Wall: the logs a dark rich ironoak brown with polished gold iron bands "
                    "and big gold rivets, small gold oak-leaf emblems on the front"),
    "AncientRootwall": (_MYTHIC + "the Ancient Rootwall: ancient pale silver-grey bark wood with rose-magenta glowing "
                        "vein lines painted in, pink blossom clusters and white-gold bands, small pale rune marks"),
}

# the defender each unit builds on (shared/Units.luau Base) -> its looks
BASE = {"VolleyRanger": "Ranger", "StarfallRanger": "Ranger", "DragonmawCannon": "FlameCannon",
        "PhoenixCannon": "FlameCannon", "BlizzardCrystal": "FrostCrystal", "WinterHeart": "FrostCrystal",
        "TempestObelisk": "StormObelisk", "SkybreakerObelisk": "StormObelisk", "PiercerBallista": "Ballista",
        "TitanBallista": "Ballista", "IronoakWall": "Barricade", "AncientRootwall": "Barricade"}


def look_names(unit):
    """the game names of a unit's looks: <level look>_<unit id lower case> (shared/Units LookName)"""
    return [t + "_" + unit.lower() for t in LEVELS[BASE[unit]]]
