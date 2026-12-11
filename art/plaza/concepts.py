"""Trading Plaza look: three concept paintings for Lemp to pick from (Codex, same model rule as art/tripo/pipeline.py).

  python art/plaza/concepts.py            all three
  python art/plaza/concepts.py fountain   one

Output: art/plaza/<id>/concept.png and art/plaza/log.md (names the model).
"""
import os
import sys
import time
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "art", "tripo"))
from pipeline import codex_image  # noqa: E402

REFS = [os.path.join(ROOT, "reviews", "hub", "keep-seven-phone.png"),
        os.path.join(ROOT, "art", "tripo_maps", "forest_keep", "hero.png")]

PROMPT = """Picture 1 shows phone screenshots of our friendly Roblox tower defence game's hub (the Outpost), picture 2
is one of our concept paintings. Match their look: hand-painted stylised fantasy for 9-13 year olds, chunky readable
shapes, warm saturated colours on calmer ground, light from the top-left, clean low-poly-friendly forms that can be
built in Roblox (not photo-real, not glossy plastic, no thin fiddly parts).

Use your image generation tool to paint ONE wide 16:9 concept painting of a new place in this game: the TRADING
PLAZA, a social square where up to 24 players walk around, show off their pets and gear, and trade with each other.
Seen from high up at a three-quarter angle so the whole layout reads, like a level designer's key art.
Theme: {theme}
Must show, clearly readable:
- the landmark in the middle: {landmark}
- {stalls}
- four or five small trade booths: a counter with two sides, where two players stand face to face to trade
- a wide open walking floor (most of the square is free space for players to gather), no clutter
- a big gate at one edge that leads back to the Outpost (the way home), clearly visible
- a few Roblox-style blocky players with pets walking around for scale (avatars about 5.5 studs, doors 8 studs high)
Rules: an original design (not any existing game's place), no text, no letters, no logos, no UI, bright daytime sun,
nothing dark or gloomy. Save the image as concept.png in the current folder. Reply only with the file path."""

OPTIONS = {
    "fountain": dict(
        theme="a sunny round market square of warm cobbles in a walled fantasy town, colourful canvas awnings, "
              "flower boxes and bunting-free banners on poles, the same green hills and round trees as the Outpost",
        landmark="a tall tiered stone fountain crowned by a big golden balance scale (the trading symbol), water "
                 "falling in three tiers into a wide round basin players can stand around",
        stalls="a ring of six market stalls round the square, each a different colour and showing its goods: "
               "eggs and pet beds, swords and shields on racks, hats and capes on stands"),
    "harbour": dict(
        theme="a sunny wooden harbour bazaar on a calm turquoise lake: broad plank boardwalks on stone piers, "
              "rope and barrels, two small merchant boats moored at the edge, green hills behind",
        landmark="a big moored merchant galleon with patched striped sails, its gangplank down onto the main deck, "
                 "next to a short round lighthouse with a brass lantern",
        stalls="market stalls along the boardwalk made from crates and sail-cloth canopies, each showing goods: "
               "eggs and pet baskets, swords and shields, hats and capes"),
    "caravan": dict(
        theme="a sunny caravan camp in a wide warm sandstone canyon with a small palm oasis pool, patterned rugs on "
              "the sand floor, colourful tents, hot-air balloons tied up at the edge",
        landmark="a giant patched hot-air balloon tethered over the middle of the camp, its basket a raised round "
                 "platform players can climb to by a wide ramp",
        stalls="six merchant tents and wagons in a loose ring, each a different colour and showing goods: eggs and "
               "pet cushions, swords and shields, hats and capes"),
}


def paint(key):
    d = os.path.join(HERE, key)
    os.makedirs(d, exist_ok=True)
    model = codex_image(PROMPT.format(**OPTIONS[key]), REFS, os.path.join(d, "concept.png"), d)
    with open(os.path.join(HERE, "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- {time.strftime('%Y-%m-%d %H:%M')} {key} concept painting by {model}\n")
    print(key, "done by", model, flush=True)


if __name__ == "__main__":
    keys = sys.argv[1:] or list(OPTIONS)
    with ThreadPoolExecutor(len(keys)) as pool:
        list(pool.map(paint, keys))
