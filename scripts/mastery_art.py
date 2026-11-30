"""Tower mastery banners (Config.TowerMastery: mastery_veteran, mastery_champion), the Ranger art workflow of
docs/tower-pipeline.md for one small prop each:
  python scripts/mastery_art.py target veteran|champion     Codex paints the target picture -> art/ref3d/mastery_<tier>.png
The champion is painted from the veteran's picture (the same banner, clean, gold trim), so the two stay one object.
One painting job at a time, in the foreground (Codex fails in the background)."""
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from prop_paint import find_codex  # noqa: E402,F401
import prop_paint  # noqa: E402

STYLE = os.path.join(ROOT, "art", "ref3d", "tower_ranger_l1.png")
OUT = os.path.join(ROOT, "art", "ref3d")

BANNER = """a small standing war banner for a hand-painted fantasy tower defense game: a sturdy squared wooden pole
(dark warm wood with grain) with a short wooden crossbar near the top, a brass cap on the pole's top and a small iron
spike at its foot; from the crossbar hangs one tall cloth banner, deep royal blue, with a big simple cream emblem in its
middle (a five-point star over a chevron), tied to the crossbar with three rope loops. The cloth hangs with a gentle
sag and soft folds"""

TIERS = {
    "veteran": BANNER + """. VETERAN version: battle-scarred and old: the blue is faded and dusty, the cloth's bottom edge is
torn into ragged strips, two small holes and a long tear in the cloth, a scorched corner, a patch sewn on with big
stitches; the brass cap is dull and dented, the wood scratched. Proud, not sad.""",
    "champion": """the SAME banner as image 1 (keep its exact shape, size, pole, crossbar, rope loops, emblem and
pose), now the CHAMPION version: brand new and splendid: rich deep royal blue cloth, clean and whole, its bottom
edge cut in a clean swallowtail, a broad bright gold trim border all round the cloth, the emblem in gold, a polished
gold cap and a gold ball finial on the pole, two small gold tassels on the crossbar's ends""",
}

PROMPT = """Paint {what}.

Style: copy the painting style of the reference picture exactly (soft painterly strokes, chunky stylised shapes with
slightly exaggerated proportions, rich warm shading with light from the top left, a gentle rim light, small painted
details, no outlines drawn round the object). Family-friendly, warm, readable at phone size.

View: the whole banner, standing upright, seen in three-quarter view from slightly above (camera about 15 degrees
above level), the cloth turned about 40 degrees from facing the viewer so both its face and its thickness show.
The banner fills about 85 percent of the image's height, centred. Plain pure white background, no ground, no grass,
no shadow, no text, no border, nothing else in the picture. Square image.

Use your image generation tool with the reference picture(s) and save the result as {name} in the current folder.
Reply only with the file path."""


def main():
    step, tier = sys.argv[1], sys.argv[2]
    if step == "target":
        out = os.path.join(OUT, f"mastery_{tier}.png")
        images = [STYLE] if tier == "veteran" else [os.path.join(OUT, "mastery_veteran.png"), STYLE]
        what = TIERS[tier]
        if tier == "champion":
            what = "image 1 again: " + what + ". Image 2 is only a style reference"
        if os.environ.get("MASTERY_KEEP") and os.path.exists(out):
            shutil.copy(out, out[:-4] + "_prev.png")
        prop_paint.codex_paint(PROMPT.format(what=what, name="{name}"), out, images)
        print(out)


if __name__ == "__main__":
    main()
