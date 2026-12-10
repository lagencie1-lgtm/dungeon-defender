"""Paint grade for a Tripo map piece, then the same blind judge alone (no Tripo credits).

  python art/tripo_maps/regrade.py <id> <label> <new_label> <preset>

Copies <id>/game/<label>.fbx and its paint to <id>/game_<new_label>/, grades the paint (preset below), renders
the phone stand-ins and 16-side turntable and asks the judge 3 times like maps.py post. Round 11 (2026-12-10): the
judge kept marking the Tripo paint as "waxy, washed out, soft gradients"; this tests whether a contrast and colour
grade alone lifts it."""
import json
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
_argv = list(sys.argv)
sys.argv = sys.argv[:1]
import maps  # noqa: E402
sys.argv = _argv
P = maps.P
from PIL import Image, ImageEnhance, ImageFilter  # noqa: E402

PRESETS = {
    # basalt: deeper plum shadows, crisper planes, lava kept bright (hot pixels left alone)
    "basalt": dict(contrast=1.3, gamma=1.2, sat=0.9, sharpen=180, hot=True, tint=(0.86, 0.88, 1.08)),
    # forest: olive shadows in moss, cooler rock, deeper bark
    "forest": dict(contrast=1.3, gamma=1.2, sat=1.12, sharpen=180, hot=False, tint=(0.97, 1.0, 1.02)),
}


def grade(src, dst, p):
    im = Image.open(src).convert("RGB")
    orig = im
    lut = [min(255, round(255 * (i / 255) ** p["gamma"])) for i in range(256)] * 3
    im = im.point(lut)
    im = ImageEnhance.Contrast(im).enhance(p["contrast"])
    im = ImageEnhance.Color(im).enhance(p["sat"])
    r, g, b = im.split()
    tr, tg, tb = p["tint"]
    im = Image.merge("RGB", (r.point(lambda v: min(255, round(v * tr))), g.point(lambda v: min(255, round(v * tg))),
                             b.point(lambda v: min(255, round(v * tb)))))
    im = im.filter(ImageFilter.UnsharpMask(radius=3, percent=p["sharpen"], threshold=2))
    if p["hot"]:
        # keep the lava: where the original is hot orange (red high, blue low, bright), use a brightened original
        hot = orig
        px_o, (w, h) = orig.load(), orig.size
        m = Image.new("L", orig.size, 0)
        pm = m.load()
        for y in range(h):
            for x in range(w):
                rr, gg, bb = px_o[x, y]
                if rr > 200 and gg > 110 and bb < 90:
                    pm[x, y] = 255
        m = m.filter(ImageFilter.GaussianBlur(1.5))
        im = Image.composite(ImageEnhance.Brightness(hot).enhance(1.08), im, m)
    im.save(dst)


def main(id, label, new, preset):
    d = maps.folder(id)
    src = os.path.join(d, "game")
    out = os.path.join(d, f"game_{new}")
    os.makedirs(out, exist_ok=True)
    shutil.copy(os.path.join(src, label + ".fbx"), os.path.join(out, label + ".fbx"))
    grade(os.path.join(src, label + "_paint.png"), os.path.join(out, label + "_paint.png"), PRESETS[preset])
    Image.open(os.path.join(out, label + "_paint.png")).resize((1024, 1024), Image.LANCZOS).save(
        os.path.join(out, label + "_paint_1024.png"))
    t = P.render(os.path.join(out, label + ".fbx"), d, new)
    painting = os.path.join(d, "hero.png")
    mean, flaws, who = maps.judge_alone(id, painting, (t[360], os.path.join(d, f"{new}_turntable16_paint.png")))
    keep = sum(mean["tripo"].values()) / 4 >= 7
    res = dict(id=id, label=new, base=label, preset=preset, scores=mean, judge=who, effort=P.EFFORT, flaws=flaws[:6],
               keep=keep)
    json.dump(res, open(os.path.join(d, f"{new}_result.json"), "w"), indent=1)
    with open(os.path.join(HERE, "RESULTS.md"), "a", encoding="utf-8") as f:
        f.write(f"| {id} | {new} ({label} + {preset} grade) | | " + " / ".join(str(mean["tripo"][k]) for k in maps.JKEYS)
                + f" | new piece | {'yes' if keep else 'no'} |\n")
    maps.log(id, f"regrade {new} ({label} + {preset}): judge {who} {P.EFFORT}: {mean}, keep={keep}")
    print(json.dumps(res, indent=1))


if __name__ == "__main__":
    main(*sys.argv[1:5])
