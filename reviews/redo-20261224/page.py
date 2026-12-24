"""The before and after list of all 114 pieces. python page.py <folder> <takes>   (pictures and index.html, ready to publish)"""
import html
import json
import os
import statistics
import sys

from PIL import Image

import check as C

out, takes = sys.argv[1], [os.path.join(C.GAL, t) for t in sys.argv[2].split(",")]
os.makedirs(out, exist_ok=True)
R = json.load(open(os.path.join(C.HERE, "result.json")))
KEEP = json.load(open(os.path.join(C.HERE, "keep_live.json"))) if os.path.exists(os.path.join(C.HERE, "keep_live.json")) else []
SAME = ("map_magma_spires_b", "raid_seal", "pet_starunicorn", "gear_hood", "gear_hood_lanternwood", "gear_tunic", "keep_field_bush")
LEMP = ("icon item_mail", "icon scrap", "icon unit_ancientrootwall", "tower_barricade_root_ancientrootwall")
SETS = "Brambleguard Cinderforge Hearthwatch Lanternwood Moonstone Riftkeeper Rimewarden Suncrest".split()


def nice(k):
    k = k.replace("icon ", "").replace("worn ", "")
    for a, b in (("mapkit_", ""), ("keep_field_", ""), ("keep_", ""), ("map_", ""), ("gear_", ""), ("tower_", ""), ("unit_", ""), ("pet_", ""), ("item_", "")):
        if k.startswith(a):
            k = k[len(a):]
            break
    k = k.replace("starunicorn", "star unicorn").replace("ancientrootwall", "ancient root wall").replace("ironoakwall", "iron oak wall").replace("titanballista", "titan ballista").replace("dragonmawcannon", "dragonmaw cannon")
    w = [x.capitalize() if x.capitalize() in SETS else x for x in k.split("_")]
    if w[-1] in ("forest", "magma", "crystal") and len(w) > 1 and w[0] != "tree":
        w = w[:-1] + [", " + {"forest": "forest map", "magma": "lava map", "crystal": "crystal map"}[w[-1]]]
    t = " ".join(w).replace(" ,", ",").replace("l1", "level 1").replace("l3", "level 3").replace("cuisse", "thigh guard").replace("greave", "shin guard").replace("bracer", "arm guard")
    return t[0].upper() + t[1:]


def how(k):
    if k.startswith("icon "):
        return "White box cut away" if k.endswith("chest_raid") else "Drawn again" if k.endswith("raid_shield") else "Painted again"
    if k.startswith("worn "):
        return "New arm and leg pieces, jewel sits on the chest"
    if k in SAME:
        return "Same model, new paint"
    if k.startswith("gear_bow"):
        return "Same model, one clean string" + ("" if k.endswith("moonstone") else ", new paint")
    return "Built again in Blender, new paint"


def strip(im, name, w=760, h=250):
    f = min(w / im.width, h / im.height)
    im = im.resize((int(im.width * f), int(im.height * f)), Image.LANCZOS)
    s = Image.new("RGB", (w, h), im.getpixel((3, im.height // 2)))
    s.paste(im, ((w - im.width) // 2, (h - im.height) // 2))
    s.save(os.path.join(out, name), quality=84)


def shots(k, i):
    if k.startswith("icon "):
        n = k[5:]
        for v, p in (("old", os.path.join(C.ROOT, C.ICONS[n])), ("new", os.path.join(C.ROOT, "art", "redo", "icons", n + ".png"))):
            im = Image.open(p).convert("RGBA").resize((320, 320), Image.LANCZOS)
            s = Image.new("RGB", (340, 340), (52, 58, 74))
            s.paste(im, (10, 10), im)
            s.save(os.path.join(out, "p%d-%s.jpg" % (i, v)), quality=88)
        return
    for v, folders in (("old", [C.LIVE]), ("new", takes)):
        im = None
        for f in folders:
            C.B.GAL = f
            if k.startswith("worn "):
                row = [C.B.open_("%s-worn%s" % (k[5:], x)) for x in ("front", "side", "back", "feet")]
                if all(row):
                    im = Image.new("RGB", (1400, 432))
                    for j, a in enumerate(row):
                        im.paste(a.crop((a.width // 2 - 300, 0, a.width // 2 + 300, a.height)).resize((350, int(a.height * 350 / 600)), Image.LANCZOS), (j * 350, 0))
            else:
                a = C.B.open_(("" if v == "old" else "trial_") + k + "-sides") or (C.B.open_("trial_well-sides") if v == "new" and k == "keep_well" else None)
                im = C.B.trim_row(a) if a else im
        strip(im, "p%d-%s.jpg" % (i, v))


g = lambda x: ("%.1f" % x)
groups = {}
for i, k in enumerate(C.KEYS):
    shots(k, i)
    groups.setdefault(R[k]["group"], []).append((i, k))
NAMES = {"Map pieces": "Map pieces", "Outpost": "Outpost", "Gear pieces": "Weapons and armour pieces", "Armour sets, worn": "Armour sets on the hero", "Defenders": "Defenders", "Skins": "Skins",
         "Summoned units": "Summoned units", "Pets": "Pet", "Monsters and bosses": "Raid seal", "Icons": "Icons and pictures"}
order = [x for x in NAMES if x in groups]
mean = lambda l: statistics.mean(l)
body, nav = "", ""
for n, name in enumerate(order):
    ks = groups[name]
    a, b = mean([R[k]["old_mean"] for _, k in ks]), mean([R[k]["new_mean"] for _, k in ks])
    nav += '<a href="#g%d"><span>%s <i>%d</i></span><b>%s</b><b class="n">%s</b></a>' % (n, html.escape(NAMES[name]), len(ks), g(a), g(b))
    cards = ""
    for i, k in sorted(ks, key=lambda x: -(R[x[1]]["new_mean"] - R[x[1]]["old_mean"])):
        r, ic = R[k], k.startswith("icon ")
        note = "" if k not in KEEP else " I would keep the live arm and leg pieces and only take the jewel on the chest." if k.startswith("worn ") else " Lemp keeps the live one." if k in LEMP else " I would keep the live one."
        cards += ('<article class="%s"><h3>%s</h3><p>%s. New preferred %d of %d times.%s</p><div class="pair"><figure><img src="p%d-old.jpg" alt="%s, live now" loading="lazy"><figcaption>Live now <b>%s</b></figcaption></figure>'
                  '<figure class="new"><img src="p%d-new.jpg" alt="%s, new" loading="lazy"><figcaption>New <b>%s</b></figcaption></figure></div></article>') % (
            "ic" if ic else "", html.escape(nice(k)), how(k), r["won"], r["asked"], note, i, html.escape(nice(k)), g(r["old_mean"]), i, html.escape(nice(k)), g(r["new_mean"]))
    body += '<section id="g%d"%s><h2>%s</h2><p>%s before, %s after on average.</p><div class="cards">%s</div></section>' % (n, ' class="alt"' if n % 2 == 0 else "", html.escape(NAMES[name]), g(a), g(b), cards)
A = [R[k] for k in C.KEYS]
old, new = mean([r["old_mean"] for r in A]), mean([r["new_mean"] for r in A])
won, asked = sum(r["won"] for r in A), sum(r["asked"] for r in A)
better = sum(r["new_mean"] > r["old_mean"] for r in A)
T = [R[k] for k in C.KEYS if k not in KEEP]
good, still = sum(r["new_mean"] >= 8 for r in A), sum(r["new_mean"] <= 6 for r in A)
oldgood, oldstill = sum(r["old_mean"] >= 8 for r in A), sum(r["old_mean"] <= 6 for r in A)
json.dump({"old": old, "new": new, "won": won, "asked": asked, "better": better, "good": good, "still": still, "oldgood": oldgood, "oldstill": oldstill}, open(os.path.join(C.HERE, "sum.json"), "w"))
page = f'''<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>Before and after: 114 pieces</title>
<meta name="claude:search" content="Before and after pictures and blind scores of 114 models, armour pieces and icons of a Roblox tower defence game, improved without new Tripo models.">
<meta name="viewport" content="width=device-width,initial-scale=1"><link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Baloo+2:wght@700&family=Nunito+Sans:wght@400;700&display=swap">
<style>:root{{color-scheme:dark}}*{{box-sizing:border-box;min-width:0}}html{{scroll-behavior:smooth}}body{{margin:0;background:#1f1a4d;color:#f3f0ff;font:16px/1.5 "Nunito Sans",system-ui,sans-serif;overflow-x:clip}}
section{{padding:clamp(26px,3.6vw,48px) max(4vw,16px)}}section>*{{max-width:1320px;margin-inline:auto}}h1,h2,h3{{font-family:"Baloo 2",system-ui,sans-serif;line-height:1.1;margin:0 0 8px}}h1{{font-size:clamp(30px,4.6vw,46px)}}h2{{font-size:clamp(26px,3.2vw,34px)}}section>h2{{margin-bottom:2px}}h3{{font-size:20px;margin:0}}
.lead p{{max-width:70ch;margin:0 0 12px}}.top{{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,400px),1fr));gap:32px;align-items:start}}
nav{{display:grid}}nav a{{display:grid;grid-template-columns:1fr 44px 44px;gap:10px;color:inherit;text-decoration:none;padding:9px 4px;border-bottom:1px solid #4a429a}}nav a:hover,nav a:focus-visible{{background:#2c2570}}nav i{{font-style:normal;opacity:.65;font-size:14px}}nav b{{text-align:right;font-family:"Baloo 2",sans-serif;font-size:18px;line-height:1.3;opacity:.75}}nav b.n{{color:#ffb347;opacity:1}}nav .h{{font-size:14px;opacity:.75}}nav .h b{{font:inherit;color:inherit}}
.alt{{background:#2c2570}}.cards{{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,400px),1fr));gap:30px 24px;margin-top:20px}}article p{{margin:0 0 8px;font-size:14.5px;opacity:.85}}
.pair{{display:grid;gap:6px}}.ic .pair{{grid-template-columns:1fr 1fr}}figure{{margin:0;background:#141036;border-radius:8px;overflow:hidden}}img{{display:block;width:100%;height:auto}}figcaption{{padding:4px 12px;display:flex;justify-content:space-between;align-items:center;font-size:14.5px}}figcaption b{{font:700 21px/1.2 "Baloo 2",sans-serif}}.new figcaption b{{color:#ffb347}}</style></head><body>
<section class="lead"><div class="top"><div><h1>Before and after: all 114 weak pieces</h1>
<p>In the new blind check the 114 pieces went from {g(old)} to {g(new)} on average. {good} now score 8 or more (before: {oldgood}), and {still} are still at 6 or below (before: {oldstill}). Side by side, Astra 6.3 preferred the new version {won} of {asked} times.</p>
<p><strong>Plan: take {len(T)} and keep the live version of {len(KEEP)}.</strong> Lemp picked the old mail, scrap and ancient root wall (its picture and its model). I would also keep the live arm and leg pieces of five armour sets (Brambleguard, Cinderforge, Moonstone, Riftkeeper, Rimewarden), those five sets on the hero, and the iron oak wall: on the hero or side by side the new ones did not beat them. The {len(T)} to take went from {g(mean([r["old_mean"] for r in T]))} to {g(mean([r["new_mean"] for r in T]))}.</p>
<p>In the new pictures of the armour sets every weapon now sits inside the fist. Before, it hung below the hand, in the live game too.</p>
<p>No new Tripo model was made. Nothing here is in the live game yet.</p>
<p>Astra judged old and new pictures mixed together with good live pieces, under random codes, twice each. It did not know which was new. All pictures come from Roblox Studio on a PC in a run's own light, not from a real phone. Astra's grades move by about half a point from one round to the next.</p>
<p>After the first full round I repaired 16 pieces that were still weak or did not match their armour, and judged those again with the seven armour sets. Their newest score counts, even where it went down. The raid seal was first described to Astra as a monster. With the right description both versions score 8, so its high score comes from the wording, not from the new paint.</p></div>
<nav aria-label="Groups"><a class="h" href="#g0"><span>Group</span><b>Before</b><b>After</b></a>{nav}</nav></div></section>
{body}</body></html>'''
open(os.path.join(out, "index.html"), "w", encoding="utf-8").write(page)
print(json.load(open(os.path.join(C.HERE, "sum.json"))))
