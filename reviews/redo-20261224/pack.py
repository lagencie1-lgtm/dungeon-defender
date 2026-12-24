"""Packs the page's 228 pictures into a few sheets. python pack.py <page folder> <new folder>"""
import os
import re
import sys

from PIL import Image

src, out = sys.argv[1:3]
os.makedirs(out, exist_ok=True)
page = open(os.path.join(src, "index.html"), encoding="utf-8").read()
names = re.findall(r'<img src="(p\d+-\w+\.jpg)"', page)
bysize, place = {}, {}
for n in names:
    bysize.setdefault(Image.open(os.path.join(src, n)).size, []).append(n)
s = 0
for (w, h), l in bysize.items():
    for a in range(0, len(l), 24):
        part = l[a:a + 24]
        im = Image.new("RGB", (w, h * len(part)))
        for j, n in enumerate(part):
            im.paste(Image.open(os.path.join(src, n)), (0, j * h))
            place[n] = (s, j / max(1, len(part) - 1) * 100, len(part), w, h)
        im.save(os.path.join(out, "s%d.jpg" % s), quality=86)
        s += 1


def tag(m):
    f, y, n, w, h = place[m[1]]
    return '<div class="im" role="img" aria-label="%s" style="background:url(s%d.jpg) 0 %.4f%%/100%% auto;aspect-ratio:%d/%d"></div>' % (m[2], f, y, w, h)


page = re.sub(r'<img src="(p\d+-\w+\.jpg)" alt="([^"]*)" loading="lazy">', tag, page)
assert "<img" not in page
open(os.path.join(out, "index.html"), "w", encoding="utf-8").write(page)
print(s, "sheets", len(names))
