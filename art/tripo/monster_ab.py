"""A remade monster against its current version (coordinator 2026-12-13: "judge each against the current version,
keep only winners").
  python art/tripo/monster_ab.py <id> <glb> <new label> <old label> "<the complaint it must fix>"
The new GLB goes to the kit form and phone renders (pipeline: glb_to_kit, phone stand-ins at 120/360 px, turntables),
then the blind Codex judge 3 times: both phone renders side by side in random order, scored for the phone, the shape,
the style, and how well each fixes the complaint. Writes <id>/<new>_ab.json and a sheet <id>/<new>_vs_<old>.png, logs."""
import json
import os
import random
import statistics
import subprocess
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pipeline as P  # noqa: E402

AB = """Two 3D models, A (picture 1) and B (picture 2), shown at the size a phone shows them in our friendly
hand-painted tower defence game for 9-13 year olds, for the same monster: {what}.
The game's owner said about the current one: "{complaint}".
Score each 1-10 as a 9-13 year old player would see them on a phone: phone (reads clearly at this size), shape (a
strong, appealing monster silhouette with nothing broken, missing or melted), style (fits a friendly hand-painted
fantasy game), fix (how well it answers the owner's complaint). Answer in JSON only:
{{"A": {{"phone": n, "shape": n, "style": n, "fix": n}}, "B": {{...}}, "better": "A" or "B", "flaws": ["..."]}}"""
KEYS = ("phone", "shape", "style", "fix")


def main(id, glb, new, old, complaint):
    it = P.ITEMS[id]
    d = P.folder(id)
    game = os.path.join(d, "game")
    os.makedirs(game, exist_ok=True)
    r = subprocess.run([P.BLENDER, "-b", "-P", os.path.join(HERE, "ballista_l3", "glb_to_kit.py"), "--", glb, game, new,
                        str(it["height"]), os.environ.get("TRIPO_TURN", "-90")], capture_output=True, text=True,
                       errors="ignore")
    kit = [l for l in r.stdout.splitlines() if l.startswith("KIT")]
    if not kit:
        raise SystemExit("glb_to_kit failed:\n" + r.stdout[-1500:] + r.stderr[-800:])
    Image.open(os.path.join(game, new + "_paint.png")).resize((1024, 1024), Image.LANCZOS).save(
        os.path.join(game, new + "_paint_1024.png"))
    P.render(os.path.join(game, new + ".fbx"), d, new)
    a_png, b_png = P.flat(os.path.join(d, f"{new}_phone360.png")), P.flat(os.path.join(d, f"{old}_phone360.png"))
    scores = {"new": [], "old": []}
    wins, flaws, who = 0, [], set()
    for _ in range(3):
        flip = random.random() < 0.5
        first, second = (a_png, b_png) if flip else (b_png, a_png)
        m, text = P.codex_text(AB.format(what=it["what"], complaint=complaint), [first, second], P.JUDGE_MODEL)
        j = P.parse_json(text)
        n, o = (j["A"], j["B"]) if flip else (j["B"], j["A"])
        scores["new"].append(n)
        scores["old"].append(o)
        wins += (j.get("better") == "A") == flip
        flaws += j.get("flaws", [])
        who.add(m)
    mean = {k: {s: round(statistics.mean(float(r[s]) for r in v), 1) for s in KEYS} for k, v in scores.items()}
    tot = {k: round(sum(v.values()), 1) for k, v in mean.items()}
    res = dict(id=id, new=new, old=old, complaint=complaint, scores=mean, totals=tot, new_wins=f"{wins}/3",
               keep=tot["new"] > tot["old"] and wins >= 2, judge=sorted(who), flaws=flaws[:6], kit=kit[0])
    json.dump(res, open(os.path.join(d, f"{new}_ab.json"), "w"), indent=1)
    # the sheet: old | new at phone size, the totals over each
    ims = [Image.open(p).convert("RGB") for p in (b_png, a_png)]
    h = 360
    ims = [im.resize((round(im.size[0] * h / im.size[1]), h)) for im in ims]
    sheet = Image.new("RGB", (sum(i.size[0] for i in ims) + 20, h + 40), "white")
    dr = ImageDraw.Draw(sheet)
    x = 0
    for name, im in zip((f"current ({old}) {tot['old']}/40", f"new ({new}) {tot['new']}/40, wins {wins}/3"), ims):
        sheet.paste(im, (x, 36))
        dr.text((x + 6, 8), name, fill="black")
        x += im.size[0] + 20
    sheet.save(os.path.join(d, f"{new}_vs_{old}.png"))
    P.log(id, f"A/B {new} vs {old} [{', '.join(sorted(who))}]: {tot}, new wins {wins}/3, keep={res['keep']}")
    print(json.dumps(res, indent=1))


if __name__ == "__main__":
    main(*sys.argv[1:6])
