"""Graphical check of the new defenders IN THE GAME on a phone: Codex (pipeline.JUDGE_MODEL, the Astra judge) looks at
the phone frames of a device pass (`python scripts/device_pass.py --loadout iphone_se`) next to the defender's painted
icon and scores each frame 3 times.
  python scripts/defender_frame_judge.py [Well Drum ...]     default: all fourteen (nine new, five older ones as the bar)
  python scripts/defender_frame_judge.py --levels 2          only the level 2 frames
Writes reviews/defender_frames/scores.json and reviews/defender_frames/judge.md (names the model). Nothing is uploaded."""
import json
import os
import statistics
import sys
import time

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "art", "tripo"))
import pipeline  # noqa: E402

# (FRAMES_DIR and SCORES_FILE: judge a saved set of frames into its own scores file, beside a running device pass)
FRAMES = os.environ.get("FRAMES_DIR") or os.path.join(ROOT, "reviews", "devices", "iphone_se_loadout")
OUT = os.path.join(ROOT, "reviews", "defender_frames")
CROP = (467, 381, 917, 633)   # the phone's game view inside the Studio window shot
DEFENDERS = {
    "Well": ("tower_manawell", "Mana Well, a stone well of glowing violet mana that pays mana after each wave"),
    "Drum": ("tower_wardrum", "War Drum, a big goblin-war drum that makes nearby defenders attack faster"),
    "Catapult": ("tower_catapult", "Boulder Catapult, a wooden catapult that lobs boulders very far"),
    "Bloom": ("tower_venom", "Venom Bloom, a poisonous flower that spits venom"),
    "Sower": ("tower_thorn", "Thorn Sower, a machine that scatters thorn caltrops on the road"),
    "Prism": ("tower_prism", "Sun Prism, a crystal on a stand that burns one monster with a beam of light"),
    "Gale": ("tower_gale", "Gale Totem, a carved wind totem that blows monsters back along the road"),
    "Hive": ("tower_hive", "Hornet Hive, a hive whose hornets chase monsters"),
    "Guard": ("tower_guard", "Guard Post, a small post that puts guards on the road to hold monsters"),
    # the five older defenders: the bar the new ones are compared with (same camera, same judge)
    "Ranger": ("tower_ranger", "Ranger, a wooden archer tower"),
    "Flame": ("tower_flame", "Flame Cannon, a bronze cannon that shoots fire"),
    "Frost": ("tower_frost", "Frost Crystal, an ice crystal on a stone base that slows monsters"),
    "Storm": ("tower_storm", "Storm Obelisk, a stone obelisk that shoots lightning"),
    "Ballista": ("tower_ballista", "Ballista, a giant crossbow on a wooden stand"),
}
OLD = ("Ranger", "Flame", "Frost", "Storm", "Ballista")
KEYS = ("reads", "icon", "world", "panel")
ASK = """You are a harsh art director for a hand-painted fantasy tower defence game on Roblox for 9-13 year olds, played
on a phone. Picture 1 is the painted button icon of a defender: {what}. Picture 2 is what a player sees on a small
phone right after building that defender at level {level}: the defender stands near the middle of the picture next to
the player's hero, and its info panel is open.

Score picture 2 from 1 to 10 (10 = as good as the best painted mobile tower defence games; be strict):
- "reads": at this phone size a child sees at once what the defender is and tells it from the scenery
- "icon": the model in the world is clearly the thing on the icon (shape and colours)
- "world": its painting style, colours and size fit the ground, the hero and the rest of the scene
- "panel": the info panel is easy to read and does not hide the defender
Then name the ONE most important visible flaw and the fix for it, in one sentence.
Answer with JSON only: {{"reads": n, "icon": n, "world": n, "panel": n, "flaw": "..."}}"""


def main():
    args = sys.argv[1:]
    levels = (1, 2, 3)
    if "--levels" in args:   # (--levels 2: only these levels, the other scores stay as they are)
        at = args.index("--levels")
        levels = tuple(int(n) for n in args[at + 1].split(","))
        args = args[:at] + args[at + 2:]
    names = args or list(DEFENDERS)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, os.environ.get("SCORES_FILE", "scores.json"))
    scores = json.load(open(path)) if os.path.exists(path) else {}
    lines = []
    for name in names:
        icon, what = DEFENDERS[name]
        for level in levels:
            shot = os.path.join(FRAMES, "%s%d_Defender.png" % (name, level))
            if not os.path.exists(shot):
                print("no frame", shot)
                continue
            view = os.path.join(OUT, "%s%s%d.jpg" % ("saved_" if os.environ.get("FRAMES_DIR") else "", name, level))   # (git-ignored: the device pass makes them again)
            Image.open(shot).convert("RGB").crop(CROP).resize((900, 504), Image.LANCZOS).save(view, quality=92)
            runs, who = [], set()
            for _ in range(3):
                m, text = pipeline.codex_text(ASK.format(what=what, level=level),
                                              [os.path.join(ROOT, "art", "icons", icon + ".png"), view], pipeline.JUDGE_MODEL)
                who.add(m)
                try:
                    runs.append(pipeline.parse_json(text))
                except Exception:  # noqa: BLE001
                    print("unreadable:", text[:200])
            if not runs:
                continue
            mean = {k: round(statistics.mean(float(r[k]) for r in runs), 1) for k in KEYS}
            key = "%s%d" % (name, level)
            scores[key] = {"mean": mean, "total": round(sum(mean.values()), 1), "judge": sorted(who),
                           "effort": pipeline.EFFORT, "flaws": [r.get("flaw", "") for r in runs],
                           "frame_time": time.strftime("%Y-%m-%d %H:%M", time.localtime(os.path.getmtime(shot)))}
            print(key, mean, sorted(who), flush=True)
            lines.append("| %s | %s | %s | %s |" % (key, " / ".join(str(mean[k]) for k in KEYS), ", ".join(sorted(who)),
                                                   runs[0].get("flaw", "").replace("|", "/")))
            json.dump(scores, open(path, "w"), indent=1)
    new = [v["total"] for k, v in scores.items() if k[:-1] not in OLD]
    bar = [v["total"] for k, v in scores.items() if k[:-1] in OLD]
    if new and bar:
        lines.append("| mean of 40 | new %.1f, older %.1f | | |" % (statistics.mean(new), statistics.mean(bar)))
        print("mean total of 40: new %.1f (%d frames), older %.1f (%d frames)" % (statistics.mean(new), len(new), statistics.mean(bar), len(bar)))
        for level in "123":   # (compare level with level: the level 2 looks joined on 2026-12-20)
            a = [v["total"] for k, v in scores.items() if k[:-1] not in OLD and k[-1] == level]
            b = [v["total"] for k, v in scores.items() if k[:-1] in OLD and k[-1] == level]
            if a and b:
                lines.append("| level %s mean of 40 | new %.1f, older %.1f | | |" % (level, statistics.mean(a), statistics.mean(b)))
                print("level %s: new %.1f (%d), older %.1f (%d)" % (level, statistics.mean(a), len(a), statistics.mean(b), len(b)))
    with open(os.path.join(OUT, "judge.md"), "a", encoding="utf-8") as f:
        f.write("\n## %s (effort %s; reads / icon / world / panel, mean of 3 runs)\n\n| frame | scores | judge | first flaw |\n"
                "|---|---|---|---|\n" % (time.strftime("%Y-%m-%d %H:%M"), pipeline.EFFORT) + "\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
