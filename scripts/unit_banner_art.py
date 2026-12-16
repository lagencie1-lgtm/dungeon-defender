"""Rarity banners for Rare and Epic summoned defenders (shared/Units Banners3D: unit_banner_rare, unit_banner_epic;
Lemp 2026-12-10, card "Big looks for top units"). They stand on the tower's plinth where the mastery banner stands
(TowerService setMasteryMark; an earned mastery banner wins the spot), so they are the SAME object as the mastery
banners (art/blender/mastery_banner.py, same size and spot) in other colours, with their own read at phone size:
  - cloth in the rarity's colour (Items.Rarities: Rare sky blue, Epic violet), not the mastery's royal blue
  - silver fittings, never gold (gold says Champion)
  - the foot cut to one point (a pennant), never torn (Veteran) or a swallowtail (Champion)
  - a faceted gem emblem (Rare: one gem; Epic: a big gem between two small ones), never the star and chevron
Steps:
  python scripts/unit_banner_art.py target rare|epic    Codex (pipeline.py's Sol, medium) paints the target picture
                                                        -> art/ref3d/unit_banner_<tier>.png (from the Champion's picture)
  python scripts/unit_banner_art.py sheet               reviews/units/banners/targets.png: the four banners side by side
The 3D model: blender -b -P art/blender/mastery_banner.py -- art/models/unit_banner_<tier>.fbx <tier>, then the paint
pass (scripts/prop_paint.py unit_banner_<tier> all) like the mastery banners."""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(ROOT, "art", "tripo"))
import pipeline  # noqa: E402

REF = os.path.join(ROOT, "art", "ref3d")
SHAPE = os.path.join(REF, "mastery_champion.png")

TIERS = {
    "rare": """the RARE version: the cloth is a bright clear sky blue (much lighter and more cyan than a royal blue,
like a clear summer sky), with a broad polished SILVER trim border all round the cloth (no gold anywhere); the cloth's
bottom edge is cut to ONE single point in the middle (a pennant point, no swallowtail notch); in the middle of the
cloth one big faceted gem emblem in white silver: a tall diamond shape (a rhombus) cut into four facets, the upper
left facets light, the lower right ones a cool grey-blue; the cap, the ball finial, the plate, the bar's end caps, the
two tassels and the foot are all polished silver with cool blue-white highlights""",
    "epic": """the EPIC version: the cloth is a rich deep violet purple (clearly purple, not blue), with a broad polished
SILVER trim border all round the cloth (no gold anywhere); the cloth's bottom edge is cut to ONE single point in the
middle (a pennant point, no swallowtail notch); in the middle of the cloth a gem emblem in white silver with pale
lilac facets: one big tall faceted diamond-shaped gem (a rhombus cut into four facets) with one small faceted gem on
each side of it, a little lower, like a small crown of three gems; the cap, the ball finial, the plate, the bar's end
caps, the two tassels and the foot are all polished silver with cool highlights""",
}

PROMPT = """Image 1 is a painted standing war banner from a hand-painted fantasy tower defense game for kids: a squared
wooden pole with a crossbar, a cloth banner hanging from it by three rope loops.

Paint the SAME banner again: keep its exact shape, size, pole, crossbar, rope loops, cap with a ball finial, the two
tassels on the bar's ends, the foot spike, the cloth's width and length, the pose and the camera of image 1. Change only
what this says: {what}.

Style: copy image 1's painting style exactly (soft painterly strokes, chunky stylised shapes, rich shading with light
from the top left, a gentle rim light, no outlines drawn round the object). Readable at phone size: big simple shapes,
strong value contrast between the cloth, the trim and the emblem.

The whole banner standing upright, the same three-quarter view from slightly above as image 1, filling about 85
percent of the image's height, centred. Plain pure white background, no ground, no shadow, no text, no border, nothing
else in the picture. Square image.

Use your image generation tool with image 1 as the reference and save the result as unit_banner_{tier}.png in the
current folder. Reply only with the file path."""


def target(tier):
    out = os.path.join(REF, f"unit_banner_{tier}.png")
    model = pipeline.codex_image(PROMPT.format(what=TIERS[tier], tier=tier), [SHAPE], out, REF)
    im = Image.open(out).convert("RGB")
    if im.size != (1024, 1024):
        im.resize((1024, 1024), Image.LANCZOS).save(out)
    print(f"{out} painted by {model} ({pipeline.EFFORT})")


def sheet():
    names = ["mastery_veteran", "mastery_champion", "unit_banner_rare", "unit_banner_epic"]
    W = 360
    im = Image.new("RGB", (W * 4, W + 40), "white")
    d = ImageDraw.Draw(im)
    try:
        font = ImageFont.truetype("arialbd.ttf", 20)
    except OSError:
        font = ImageFont.load_default()
    for i, n in enumerate(names):
        p = os.path.join(REF, n + ".png")
        if os.path.exists(p):
            im.paste(Image.open(p).convert("RGB").resize((W, W)), (i * W, 40))
        d.text((i * W + 10, 8), n, fill=(20, 20, 20), font=font)
    out = os.path.join(ROOT, "reviews", "units", "banners", "targets.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    im.save(out)
    print(out)


if __name__ == "__main__":
    if sys.argv[1] == "target":
        target(sys.argv[2])
    elif sys.argv[1] == "sheet":
        sheet()
