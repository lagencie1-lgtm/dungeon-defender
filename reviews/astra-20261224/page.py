"""builds the report page: python page.py <out folder>"""
import html, json, os, statistics as st, sys
from PIL import Image
import blind as B
out = sys.argv[1]
S = json.load(open("scores.json")); F = json.load(open("fixes.json")); AB = json.load(open("ab.json"))
G = os.path.join(B.ROOT, "reviews", "gallery")
m = lambda l: st.mean(l)
def shot(folder, name, to):
    B.GAL = os.path.join(G, folder)
    im = B.open_(name + "-sides")
    y = {"keep_coal": 230, "trial_coal": 230}.get(name, 130)
    im = im.crop((0, 0, 1400, 700) if "bow" in name else (0, y, 1400, y + 480))
    im = B.fit(im, 1100, 420); s = Image.new("RGB", (1100, 377), im.getpixel((2, im.height - 3)))
    s.paste(B.fit(im, 1100, 377), ((1100 - B.fit(im, 1100, 377).width) // 2, 0)); s.save(os.path.join(out, to), quality=88)
T = [("keep_well", "trial_well", "Outpost well", "Built new in Blender, then painted"),
     ("mapkit_pad_crystal", "trial_mapkit_pad_crystal", "Crystal build spot", "Built new in Blender, then painted"),
     ("keep_coal", "trial_coal", "Coal by the forge", "Built new in Blender, then painted"),
     ("mapkit_stairs_magma", "trial_mapkit_stairs_magma", "Magma stairs", "Same shape, only the paint is new"),
     ("mapkit_wall_crystal", "trial_mapkit_wall_crystal", "Crystal wall", "Same shape, only the paint is new"),
     ("gear_bow_moonstone", "trial_gear_bow_moonstone", "Moonstone bow", "Same model; doubled string and white slab cut out, one thin string")]
rows = ""
for i, (a, b, title, how) in enumerate(T):
    shot("v105b", a, "t%d-now.jpg" % i); shot("trial2", b, "t%d-new.jpg" % i)
    r = AB[a]
    rows += f'''<article><h3>{title}</h3><p>{how}. Preferred in {r["won"]} of {r["asked"]} blind comparisons.</p><div class="two">
<figure><img src="t{i}-now.jpg" alt="{title} as it is live now" loading="lazy"><figcaption>Live now <b>{m(r["live"]):.1f}</b></figcaption></figure>
<figure><img src="t{i}-new.jpg" alt="{title} trial version" loading="lazy"><figcaption>Trial <b>{m(r["trial"]):.1f}</b></figcaption></figure></div></article>'''
c = AB["icon chest_raid"]
for k, f in ((1, "chest-now.jpg"), (0, "chest-new.jpg")):
    Image.open("blind/ab/chest-0-%d.png" % k).convert("RGB").save(os.path.join(out, f), quality=88)
rows += f'''<article><h3>Raid chest picture</h3><p>The live picture has a white background, so a white box shows on the loot screen. Cutting it out is all it needs. Preferred in {c["won"]} of {c["asked"]}.</p><div class="two">
<figure><img src="chest-now.jpg" alt="Raid chest in a white box" loading="lazy"><figcaption>Live now <b>{m(c["live"]):.1f}</b></figcaption></figure><figure><img src="chest-new.jpg" alt="Raid chest cut out" loading="lazy"><figcaption>Trial <b>{m(c["trial"]):.1f}</b></figcaption></figure></div></article>'''
gr = {}
for v in S.values(): gr.setdefault(v["group"], []).append(v["mean"]["overall"])
bars = "".join(f'<div class="bar"><span>{html.escape(g)} <i>{len(l)}</i></span><div><em style="width:{m(l)*10:.0f}%" class="{"low" if m(l) < 6 else ""}"></em></div><b>{m(l):.1f}</b></div>' for g, l in sorted(gr.items(), key=lambda x: m(x[1])))
nice = lambda n: html.escape(n.replace("mapkit_", "map kit ").replace("gear_", "gear ").replace("keep_", "outpost ").replace("tower_", "defender ").replace("_", " "))
weak = "".join(f'<tr><td>{nice(n)}</td><td>{v["now"]:.1f}</td><td>{html.escape(v["method"])}</td><td>{v["expected"]:g}</td></tr>' for n, v in sorted(F.items(), key=lambda x: (x[1]["now"], x[0])))
N = len(S); low = len(F); kit = sum(v["group"] in ("Map pieces", "Outpost") for v in F.values()); good = sum(v["mean"]["overall"] >= 8 for v in S.values())
page = f'''<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>Blind art check, v105</title>
<meta name="claude:search" content="Report of a blind art review of a Roblox tower defence game: scores for {N} models and icons by group, before and after pictures of seven trial fixes made without new Tripo models, and a list of the weak assets with the suggested fix for each.">
<meta name="viewport" content="width=device-width,initial-scale=1"><link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Baloo+2:wght@700&family=Nunito+Sans:wght@400;700&display=swap">
<style>:root{{color-scheme:dark}}*{{box-sizing:border-box;min-width:0}}body{{margin:0;background:#1f1a4d;color:#f3f0ff;font:16px/1.55 "Nunito Sans",system-ui,sans-serif;overflow-x:clip}}
section{{padding:clamp(28px,4vw,56px) max(5vw,16px)}}section>*{{max-width:1240px;margin-inline:auto}}p{{max-width:68ch}}section>p{{margin-inline:auto;max-width:1240px}}
h1,h2,h3{{font-family:"Baloo 2",system-ui,sans-serif;line-height:1.08;margin:0 0 10px}}h1{{font-size:clamp(32px,5vw,50px);max-width:20ch;margin-inline:0}}h2{{font-size:clamp(26px,3.4vw,36px)}}h3{{font-size:21px}}
.top{{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,420px),1fr));gap:32px;align-items:center}}.two{{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,300px),1fr));gap:10px}}
figure{{margin:0;background:#141036;border-radius:10px;overflow:hidden}}img{{display:block;width:100%;height:auto}}figcaption{{padding:8px 14px;display:flex;justify-content:space-between;align-items:center}}figcaption b{{font:700 24px/1 "Baloo 2",sans-serif;color:#ffb347}}
.alt{{background:#2c2570}}.list{{display:grid;gap:34px}}article p{{margin:0 0 12px}}
.bar{{display:grid;grid-template-columns:minmax(0,190px) minmax(0,1fr) 40px;gap:12px;align-items:center;padding:5px 0}}.bar i{{font-style:normal;opacity:.65;font-size:14px}}.bar div{{background:#1f1a4d;border-radius:6px;height:20px;overflow:hidden}}.bar em{{display:block;height:100%;background:#8f86ff}}.bar em.low{{background:#ffb347}}
table{{border-collapse:collapse;width:100%}}td,th{{text-align:left;padding:7px 10px 7px 0;border-bottom:1px solid #4a429a;vertical-align:top}}li{{margin-bottom:8px;max-width:72ch}}@media(max-width:600px){{table{{font-size:13px}}.bar{{grid-template-columns:118px minmax(0,1fr) 34px;font-size:14px}}}}</style></head><body>
<section><div class="top"><div><h1>Yes, the weak art can get better without new Tripo models</h1>
<p>Astra 6.3 graded {N} live models and icons blind, twice each. {good} score 8 or more. {low} score 6 or less, and {kit} of those are the old map and Outpost pieces built in Blender.</p>
<p>Seven weak pieces were fixed as a trial. Astra preferred the new version in every blind comparison ({sum(r["won"] for r in AB.values())} of {sum(r["asked"] for r in AB.values())}). The six 3D pieces went from {m([m(AB[t[0]]["live"]) for t in T]):.1f} to {m([m(AB[t[0]]["trial"]) for t in T]):.1f} on average. Nothing in the live game has changed.</p></div>
<div class="two"><figure><img src="t0-now.jpg" alt="Live well"><figcaption>Live now <b>{m(AB["keep_well"]["live"]):.1f}</b></figcaption></figure><figure><img src="t0-new.jpg" alt="Trial well"><figcaption>Trial <b>{m(AB["keep_well"]["trial"]):.1f}</b></figcaption></figure></div></div></section>
<section class="alt"><h2>Old map and Outpost pieces are the weakest</h2><p>Mean grade per group, 1 to 10. The small number is how many assets were graded.</p><div>{bars}</div></section>
<section><h2>The seven trials</h2><p>All pictures come from Roblox Studio in a run's own light. Grades come from judging each picture on its own; only the raid chest was graded side by side.</p><div class="list">{rows}</div></section>
<section class="alt"><h2>What would help, in order</h2><ol>
<li><b>Repaint or rebuild the {kit} old map and Outpost pieces.</b> Most wear very small textures (256 or 512 pixels), which is why they look blurry. Both ways of fixing them worked in the trials. The trial pieces landed between 6 and 8, so expect about 7, not 10.</li>
<li><b>Fix the bows.</b> Astra saw a doubled string on most of the nine bows: the model has one and the game adds another. The trial shows the repair.</li>
<li><b>Swap the Outpost lantern.</b> The game already has a better one: the Outpost lantern scores 4.0, the forest map's lantern 8.0. This needs no new art at all.</li>
<li><b>Move the amulets.</b> In five of the eight armour sets the chest jewel floats in front of the body. That should be a position change, not new art. It has not been tried yet.</li>
<li><b>Cut out the raid chest picture.</b> The new file is ready. The raid shield picture also has a solid background.</li>
<li><b>Calm the armour colours.</b> Full sets average {m(gr["Armour sets, worn"]):.1f} because hood, plates and boots melt into one colour on a phone. Astra suggests a repaint. No armour was tried, so this is a suggestion only.</li></ol>
<h2>Where it probably will not be enough</h2><p>Astra believes all {low} weak assets can improve without Tripo. I would trust that for walls, stones, wood and crystals. Of the 18 armour and weapon pieces it wants rebuilt by hand in Blender, the curved ones are the riskiest, because that method is poor at organic shapes.</p></section>
<section><h2>All {low} assets at 6 or below</h2><p>The expected grade is Astra's estimate. In the trials it was about one point too hopeful.</p><table><thead><tr><th>Asset</th><th>Now</th><th>Best fix</th><th>Expected</th></tr></thead><tbody>{weak}</tbody></table></section>
<section class="alt"><h2>How it was checked</h2><p>Each asset was photographed from four sides, and most also at real size next to the hero on a phone frame. Astra saw a random code and the kind of thing, never its name or an older grade. The two rounds differ by {m([v["spread"] for v in S.values()]):.1f} points on average. This was done on a PC in Studio, not on a real phone. A first set of pictures caught some paints before they were sharp, so it was thrown away and everything was photographed again. Shoulder pads were only judged as part of the worn sets.</p></section>
</body></html>'''
open(os.path.join(out, "index.html"), "w", encoding="utf-8").write(page)
print(N, low, kit, good)
