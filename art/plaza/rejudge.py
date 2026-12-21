"""Blind re-judge of the Trading Plaza models (2026-12-13, the redo round): every live model and every new try is
scored ALONE against its painting by the same Codex judge (pipeline.JUDGE_MODEL, medium, 3 runs), so old and new are measured
the same day the same way. The stall's grey stand-in is scored from the in-game phone view.

  python art/plaza/rejudge.py model <id> <label>        -> <id>/<label>_rejudge.json
  python art/plaza/rejudge.py ingame <id> <jpg> <name>  -> <id>/<name>_rejudge.json
  python art/plaza/rejudge.py table                     -> prints every rejudge result
"""
import json
import os
import statistics
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import plaza  # noqa: E402

M, P = plaza.M, plaza.M.P
KEYS = M.JKEYS

INGAME = """You are a harsh, independent art director for stylised hand-painted fantasy games (Roblox, for 9-13 year
olds, played on phones). Picture 1 is the concept painting of a prop for {map}: {what}. Its job: {job}.
Picture 2 is a phone screenshot from the game: the prop as it is in the game now is the {where}.
Score that prop in the game 1-10: phone (reads clearly and attractively at phone size), shape (a strong, crafted
silhouette, true to the painting), paint (a clean hand-painted look, no blotchy, muddy or flat grey surfaces), fit
(makes this place more beautiful). 7 = good enough to ship in a polished game. Then its 3 biggest flaws.
Answer ONLY with JSON: {{"M":{{"phone":n,"shape":n,"paint":n,"fit":n}},"flaws":["..."]}}"""


def save(pid, name, mean, flaws, who, runs):
    res = dict(id=pid, label=name, scores=mean, avg=round(sum(mean.values()) / 4, 2), judge=who, effort=P.EFFORT,
               runs=runs, flaws=flaws[:6])
    json.dump(res, open(os.path.join(HERE, pid, f"{name}_rejudge.json"), "w"), indent=1)
    M.log(pid, f"rejudge {name}: judge {who} {P.EFFORT}, {runs} runs: {mean} avg {res['avg']}")
    print(json.dumps(res, indent=1))


def model(pid, label, runs=3):
    d = os.path.join(HERE, pid)
    new = (os.path.join(d, f"{label}_phone360.png"), os.path.join(d, f"{label}_turntable16_paint.png"))
    mean, flaws, who = M.judge_alone(pid, os.path.join(d, "hero.png"), new, runs)
    save(pid, label, mean["tripo"], flaws, who, runs)


def ingame(pid, jpg, name, where, runs=3):
    it = plaza.ITEMS[pid]
    rows, flaws, who = [], [], set()
    for _ in range(runs):
        m, text = P.codex_text(INGAME.format(map=it["map"], what=it["what"], job=it["job"], where=where),
                               [os.path.join(HERE, pid, "hero.png"), jpg], P.JUDGE_MODEL)
        j = P.parse_json(text)
        rows.append(j["M"])
        flaws += j.get("flaws", [])
        who.add(m)
    save(pid, name, {s: round(statistics.mean(float(r[s]) for r in rows), 1) for s in KEYS}, flaws, sorted(who), runs)


def table():
    for pid in sorted(plaza.ITEMS):
        d = os.path.join(HERE, pid)
        for f in sorted(os.listdir(d)):
            if f.endswith("_rejudge.json"):
                r = json.load(open(os.path.join(d, f)))
                print(f"| {pid} | {r['label']} | " + " / ".join(str(r['scores'][k]) for k in KEYS) + f" | {r['avg']} |")


if __name__ == "__main__":
    c = sys.argv[1]
    if c == "model":
        model(sys.argv[2], sys.argv[3])
    elif c == "ingame":
        ingame(sys.argv[2], sys.argv[3], sys.argv[4], " ".join(sys.argv[5:]) or "plain box stall with the striped roof")
    elif c == "table":
        table()
