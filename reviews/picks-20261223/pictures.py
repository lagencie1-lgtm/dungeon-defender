"""The before and after pictures of Lemp's nine picks for the fixes page (reviews/fixcheck-20261222/report/img/<key>2-*)."""
import os
import shutil
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
REV = os.path.dirname(HERE)
IMG = os.path.join(REV, "fixcheck-20261222", "report", "img")
S = sys.argv[1]   # the folder with ulbefore/ and ulafter/ (UNIT_LOOKS shots before and after the darker paint)
sys.path.insert(0, os.path.join(REV, "fullcheck-20261221"))
import crop  # noqa: E402,F401

PHONE = (1003, 613, 1677, 918)


def save(im, name, w):
    im.convert("RGB").resize((w, round(im.height * w / im.width)), Image.LANCZOS).save(os.path.join(IMG, name), quality=88)


def part(path, x0, y0, x1, y1, box=PHONE):
    im = Image.open(path).convert("RGB").crop(box)
    return im.crop((int(im.width * x0), int(im.height * y0), int(im.width * x1), int(im.height * y1)))


maps = os.path.join(REV, "maps", "img")
save(Image.open(os.path.join(maps, "fixcheck-CursedForest-hero.jpg")), "ruin2-before.jpg", 1100)
save(Image.open(os.path.join(maps, "ruinmove2-CursedForest-hero.jpg")), "ruin2-after.jpg", 1100)
for a, b in (("trade-after.jpg", "tradecards2-before.jpg"), ("mydef-after.jpg", "variants2-before.jpg")):
    if not os.path.exists(os.path.join(IMG, b)):
        shutil.copy(os.path.join(IMG, a), os.path.join(IMG, b))
android = os.path.join(REV, "devices", "android_old")
save(part(os.path.join(android, "TradeWindow.png"), .13, .16, .87, .95), "tradecards2-after.jpg", 1000)
save(part(os.path.join(android, "Units.png"), .2, .15, .8, .94), "variants2-after.jpg", 1000)
spots = [("UnitLooks1-L3", (285, 90, 385, 220)), ("UnitLooks2-L3", (285, 90, 385, 220)), ("UnitLooks3-L3", (365, 135, 445, 232))]
for d, name in (("ulbefore", "pale2-before.jpg"), ("ulafter", "pale2-after.jpg")):
    sheet = Image.new("RGB", (3 * 360 + 20, 440), (30, 26, 24))
    for i, (shot, box) in enumerate(spots):
        t = Image.open(os.path.join(S, d, shot + ".png")).convert("RGB").crop(PHONE).crop(box)
        k = max(360 / t.width, 440 / t.height)
        t = t.resize((round(t.width * k), round(t.height * k)), Image.LANCZOS)
        sheet.paste(t.crop(((t.width - 360) // 2, (t.height - 440) // 2, (t.width + 360) // 2, (t.height + 440) // 2)), (i * 370, 0))
    save(sheet, name, 1100)
