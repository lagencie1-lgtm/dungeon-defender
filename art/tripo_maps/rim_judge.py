"""Rim pieces built in code (art/blender/map_kit.py), judged alone before they go in the game (map beauty, 2026-12-10).

  python art/tripo_maps/rim_judge.py <piece> <theme> [label]
      Builds the piece with Blender, renders the phone stand-ins and the 16-side turntable, and asks the blind Codex
      judge 3 times (picture 1 = the map's target painting as the style and mood reference). Kept at a mean of 7 or
      better over phone/shape/paint/fit (the ship bar). Writes rim/<label>_result.json and a line in RESULTS.md."""
import json
import os
import statistics
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.argv_saved = list(sys.argv)
sys.argv = sys.argv[:1]
import maps  # noqa: E402  (the Codex helpers and renders)
sys.argv = sys.argv_saved
P = maps.P
ROOT = maps.ROOT
RIM = os.path.join(HERE, "rim")
MAPS = {
    "magma": ("Magma Fortress (a dwarven fortress in a volcano crater)", "MagmaFortress"),
    "forest": ("Cursed Forest (a haunted but friendly forest valley)", "CursedForest"),
    "crystal": ("Crystal Caves (a magical crystal mine cave)", "CrystalCaves"),
}
WHAT = {
    "cliff": "a basalt cliff of hexagonal columns, about 24 studs long and 15-20 high, with stepped ledges, ash on the "
             "ledges and two thin lava seams",
    "outcrop": "a mossy rock outcrop about 16 studs across: big rounded boulders, moss on top, an old root over the "
               "stones, ferny bushes at its foot",
}
JOB = "stands on the sloping rise just outside the battlefield, in groups with gaps, so the map's edge reads as a " \
      "crafted landscape from the phone battle camera and the overview"
PROMPT = """You are a harsh, independent art director for stylised hand-painted fantasy games (Roblox, for 9-13 year
olds, played on phones). Picture 1 is the target painting of the {map} battle map (the style and mood to match).
Picture 2 is a new 3D prop for that map at phone size from the game's camera, picture 3 the prop from 16 sides.
The prop: {what}. Its job: {job}.
Score the PROP 1-10: phone (reads clearly and attractively at phone size), shape (a strong, crafted silhouette from
every side, no broken or melted parts), paint (a clean hand-painted look, no blotchy or muddy texture), fit (makes
this map more beautiful, matches the painting's style). 7 = good enough to ship in a polished game. Then its 3
biggest flaws with a concrete fix each.
Answer ONLY with JSON: {{"M":{{"phone":n,"shape":n,"paint":n,"fit":n}},"flaws":["..."]}}"""


def main(piece, theme, label):
    os.makedirs(RIM, exist_ok=True)
    fbx = os.path.join(RIM, f"{label}.fbx")
    r = subprocess.run([P.BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "map_kit.py"), "--", fbx, piece, theme],
                       capture_output=True, text=True, errors="ignore")
    tris = int(next(l.split()[1] for l in r.stdout.splitlines() if l.startswith("TRIANGLES")))
    t = P.render(fbx, RIM, label)
    mapname, mapid = MAPS[theme]
    painting = os.path.join(ROOT, "reviews", "maps", "beauty", f"target-{mapid}-overview.jpg")
    rows, flaws, who = [], [], set()
    for _ in range(3):
        m, text = P.codex_text(PROMPT.format(map=mapname, what=WHAT[piece], job=JOB),
                               [painting, P.flat(t[360]), os.path.join(RIM, f"{label}_turntable16_paint.png")], P.JUDGE_MODEL)
        j = P.parse_json(text)
        rows.append(j["M"])
        flaws += j.get("flaws", [])
        who.add(m)
        print(m, j["M"], flush=True)
    mean = {k: round(statistics.mean(float(r[k]) for r in rows), 1) for k in maps.JKEYS}
    keep = sum(mean.values()) / 4 >= 7
    res = dict(piece=piece, theme=theme, label=label, tris=tris, scores=mean, judge=sorted(who), effort=P.EFFORT,
               flaws=flaws[:6], keep=keep)
    json.dump(res, open(os.path.join(RIM, f"{label}_result.json"), "w"), indent=1)
    with open(os.path.join(HERE, "RESULTS.md"), "a", encoding="utf-8") as f:
        f.write(f"| rim {piece} {theme} | {label} | {tris} | " + " / ".join(str(mean[k]) for k in maps.JKEYS)
                + f" | code piece | {'yes' if keep else 'no'} |\n")
    print(json.dumps(res, indent=1))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else f"{sys.argv[1]}_{sys.argv[2]}")
