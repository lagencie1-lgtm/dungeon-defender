"""Blind fit judge for the hero's gear (Lemp 2026-12-13: "make adaptions and checks in cycles with blind tests ...
We need all skins and models to be 10/10"). For each faction set: one sheet of the hero wearing the set on every test
avatar (rows) from every view (columns), cut from a sets film (scripts/film.ps1 -Project test/setsfilm.project.json).
Codex (pipeline.JUDGE_MODEL, medium) scores how each piece FITS the body, 0-10, 3 runs; it is not told which round,
set or change it sees. A piece is done (10/10) when the film's number checks pass on every avatar AND the judge gives
it a median of 9.5+ over 5 runs with no run under 9 (cycle 7: the same code scored +-2 between runs, coordinator). Scores go to reviews/gear_fit/cycles.md.
Calibration (coordinator 2026-12-14: the reviewer gives clearly fine weapons 9, so 9.5 was no fair bar): the film also
shoots known-perfect gear built round each avatar (set "Calibration", Film.server), judged blind in the same runs as
the sets. A piece PASSES when its median is at least the calibration median (its head and armour scores together)
AND the reviewer names no fit flaw for it (the median run lists none), with the film's number checks passing too.
Run: python art/tripo/gear_fit_judge.py <film name, e.g. helmfit6-phonehq> <cycle label> [set ...]
"""
import json
import os
import random
import re
import statistics
import subprocess
import sys
import time

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pipeline as P  # noqa: E402

ROOT = P.ROOT
FILM = os.path.join(ROOT, "tools", "film")
OUT = os.path.join(ROOT, "reviews", "gear_fit")
FFMPEG = sorted(__import__("glob").glob(r"C:\Projekte\dungeon-defender\tools\ffmpeg\*\bin\ffmpeg.exe"))[-1]
# the phone screen inside the Studio window (iPhone 13 view, film.ps1 phonehq), as fractions of the frame
SCREEN = (0.30, 0.43, 0.70, 0.76)

ASK = """Pictures of a Roblox hero character wearing one set of fantasy gear, for a friendly game played by 9-13 year
olds on phones. Each row is a different player avatar (different head size, hair, body), each column a different
camera view (full body, close, straight at the face, from the side, the body from the front, from behind, close on the forearms, the right arm raised forward like an attack). Judge ONLY how well each worn piece FITS the
character, as a player would see it on a phone: placed on the right body part, centred, facing the way the body faces,
the right size for that body part, covering what it should, nothing floating in the air or sunk into the body, no face
or head poking out through a helmet, no gaps, the same good fit on every avatar.
Pieces: "head" (the helmet, hood or crown), "armor" (the chest/body armor), "weapon" (the held weapon),
"bracers" (the guards round both forearms; null if the character wears none), "shoulders" (the shoulder pads on
both upper arms; null if the character wears none: they should sit on top of the shoulders and upper arms like caps,
touching them, not float beside them).
Score each 0-10 (10 = fits perfectly on every avatar and view, like gear made for this character; 5 = clearly wrong
in some views; 0 = not wearable). Ignore the art style, the colours and the background. List only real fit flaws;
an empty list for a piece that has none.
Answer in JSON only: {"head": n, "armor": n, "weapon": n, "bracers": n or null, "shoulders": n or null,
"head_flaws": ["short"], "armor_flaws": ["short"], "weapon_flaws": ["short"], "bracers_flaws": ["short"],
"shoulders_flaws": ["short"]}"""


# (2026-12-15, leg guards) the leg rounds: only the leg shots, only the leg guards judged
LEGS = os.environ.get("FIT_LEGS") == "1"
LEG_VIEWS = ("full", "legs", "legsback", "boots", "amulet", "walk", "attack")   # (+ boots, amulet 2026-12-17)
ASK_LEGS = """Pictures of a Roblox hero character wearing one set of fantasy gear, for a friendly game played by 9-13
year olds on phones. Each row is a different player avatar (different body), each column a different camera view (full
body, close on the legs from the front, close on the legs from behind, close on the feet, close on the chest, mid-stride
from the side with one leg forward and the knees bent, the right arm raised forward like an attack). Judge three things.
FIRST the LEG GUARDS (the thigh guards and shin guards round both legs) and how well they
FIT, as a player would see it on a phone: on the right leg part, centred round it, the right size, covering the legs
so no plain trousers or bare leg show between or around them (the feet and the avatar's own shoes are not part of the guards and may show: a dark or black shoe top under the shin guard is the shoe, not a gap), nothing floating or sunk
into the body, front and back both covered, going with the legs when they swing, no clipping through each other or
the body armour when the legs bend, the same good fit on every avatar.
Score 0-10 (10 = fits perfectly on every avatar and view, like gear made for this character; 5 = clearly wrong in some
views; 0 = not wearable; null if the character wears no leg guards). Ignore the art style, the colours and the
background. List only real fit flaws; an empty list if there are none.
SECOND the BOOTS: on both feet, the right size for the feet, sole on the ground line, toe pointing the way the body
faces, no bare foot or avatar shoe poking out, meeting the shin guard without a gap, going with the feet mid-stride.
THIRD the AMULET (the pendant on the chest): centred on the upper chest, resting on the chest or armour (not floating
in front of it, not sunk into it), a sensible size, facing forward.
Score each the same way (null if the character does not wear that piece).
Answer in JSON only: {"legs": n or null, "legs_flaws": ["short"], "boots": n or null, "boots_flaws": [], "amulet": n or null, "amulet_flaws": []}"""


def frame(clip, t, path, crop=SCREEN):
    x0, y0, x1, y1 = crop
    vf = "crop=iw*%.3f:ih*%.3f:iw*%.3f:ih*%.3f" % (x1 - x0, y1 - y0, x0, y0)
    subprocess.run([FFMPEG, "-loglevel", "error", "-y", "-ss", "%.2f" % t, "-i", clip, "-frames:v", "1", "-vf", vf, path],
                   check=True)


def sheets(film, sets_wanted):
    clip = os.path.join(FILM, film + ".mp4")
    marks = [l.rstrip("\n").split("\t") for l in open(os.path.join(FILM, film + ".marks.txt"), encoding="utf-8") if "\t" in l]
    marks = [(t.replace(",", ""), name) for t, name in marks]   # (2026-12-17: films past 1000 s write "1,099.1")
    # (cycle 11, fit21: ffmpeg started 0.8 s later than in fit20, after a PC restart, and every frame showed the NEXT
    # shot) the clip's start lag, from where the film end mark falls in the clip: film.ps1 stops ffmpeg about 2.8 s
    # after "film end" (fit20, whose sheets were right)
    probe = subprocess.run([FFMPEG, "-i", clip], capture_output=True, text=True).stderr
    dm = re.search(r"Duration: (\d+):(\d+):([\d.]+)", probe)
    end = [float(t) for t, name in marks if name == "film end"]
    lag = 0.0
    if dm and end:
        dur = int(dm.group(1)) * 3600 + int(dm.group(2)) * 60 + float(dm.group(3))
        lag = max(0.0, end[0] + 2.8 - dur)
    print("clip start lag %.1f s" % lag, flush=True)
    shots = {}
    for t, name in marks:
        m = re.match(r"set (\w+) (\w+) (full|close|face|side|body|back|backclose|arms|attack|legs|legsback|boots|amulet|walk)$", name)
        if m:
            shots.setdefault(m.group(1), {}).setdefault(m.group(2), {})[m.group(3)] = float(t)
    tmp = os.path.join(OUT, "_frames")
    os.makedirs(tmp, exist_ok=True)
    out = {}
    for s, avatars in shots.items():
        if sets_wanted and s not in sets_wanted:
            continue
        views = [v for v in (LEG_VIEWS if LEGS else ("full", "close", "face", "side", "body", "back", "backclose", "arms",
                 "attack")) if any(v in a for a in avatars.values())]
        cw, chh = 260, 214
        sheet = Image.new("RGB", (cw * len(views), chh * len(avatars)), (200, 200, 200))
        for r, (a, vs) in enumerate(avatars.items()):
            for c, v in enumerate(views):
                if v in vs:
                    p = os.path.join(tmp, f"{film}_{s}_{a}_{v}.png")
                    frame(clip, max(0.0, vs[v] + 0.9 - lag), p)
                    sheet.paste(Image.open(p).convert("RGB").resize((cw, chh), Image.LANCZOS), (c * cw, r * chh))
        path = os.path.join(OUT, f"{film}_{s}.png")
        sheet.save(path)
        out[s] = path
    return out


# (2026-12-15, Codex at its usage limit until Dec 20; Lemp: "can you do something similar within claude models")
# FIT_JUDGE=claude: a fresh `claude -p` per run, told only the rules and the sheet's path (blind as the Codex judge)
CLAUDE_JUDGE = os.environ.get("FIT_JUDGE") == "claude"


def claude_text(ask, path):
    import shutil
    exe = shutil.which("claude") or "claude"
    prompt = ask + "\n\nThe pictures are in one sheet image: " + os.path.abspath(path).replace("\\", "/") + \
        " (read it with the Read tool). Answer with the JSON only."
    for _ in range(3):
        r = subprocess.run([exe, "-p", "--allowedTools", "Read", "--output-format", "text"], input=prompt,
                           capture_output=True, text=True, encoding="utf-8", errors="ignore", timeout=900)
        if r.stdout.strip():
            return "claude", r.stdout
    raise SystemExit("claude judge gave no answer: " + (r.stderr or "")[-300:])


def judge(path, runs=5):
    res = []
    for _ in range(runs):
        for tries in range(3):   # (bracer cycle 10: one answer came back as broken JSON; ask again)
            m, text = claude_text(ASK_LEGS if LEGS else ASK, path) if CLAUDE_JUDGE else \
                P.codex_text(ASK_LEGS if LEGS else ASK, [path], P.JUDGE_MODEL)
            try:
                j = P.parse_json(text)
                break
            except ValueError:
                if tries == 2:
                    raise
        j["model"] = m
        res.append(j)
    return res


if __name__ == "__main__":
    film, label, wanted = sys.argv[1], sys.argv[2], sys.argv[3:]
    os.makedirs(OUT, exist_ok=True)
    checks, achecks = {}, {}
    for l in open(os.path.join(FILM, film + ".marks.txt"), encoding="utf-8"):
        m = re.search(r"\t(armour)?fit (\w+) (\w+) .* (PASS|FAIL)$", l)
        if m:
            (achecks if m.group(1) else checks).setdefault(m.group(2), []).append(m.group(4))
    lines = [f"\n## {label} ({film}, {time.strftime('%Y-%m-%d %H:%M')})\n",
             "| set | head checks | armor checks | head | armor | weapon | bracers | shoulders | head flaws | armor flaws | bracer flaws | shoulder flaws |",
              "|---|---|---|---|---|---|---|---|---|---|---|---|"]
    allres = {}
    paths = sheets(film, wanted + (["Calibration"] if wanted else []))
    order = list(paths.items())
    if CLAUDE_JUDGE:   # (independent claude -p runs: 5 at a time)
        from concurrent.futures import ThreadPoolExecutor
        jobs = [(s, path) for _ in range(5) for s, path in random.sample(order, len(order))]
        with ThreadPoolExecutor(5) as pool:
            for (s, _p), res in zip(jobs, pool.map(lambda j: judge(j[1], 1), jobs)):
                allres.setdefault(s, []).extend(res)
    else:
        for _ in range(5):   # (blind: the calibration sheet comes in among the sets, in a new order each run)
            random.shuffle(order)
            for s, path in order:
                allres.setdefault(s, []).extend(judge(path, 1))
    cal = allres.pop("Calibration", None)
    if LEGS:
        cal_l = sorted(x.get("legs") or 0 for x in cal) if cal else []
        bar = statistics.median(cal_l) if cal_l else None
        lines = [f"\n## {label} ({film}, {time.strftime('%Y-%m-%d %H:%M')}) leg guards, judge: {'Claude (claude -p, blind)' if CLAUDE_JUDGE else P.JUDGE_MODEL}\n",
                 f"Calibration (box leg sleeves, 5 runs): {cal_l} median {bar}; pass = median >= 9 and >= the box, "
                 f"no fit flaw in the median run, number checks all pass. Box flaws: "
                 f"{'; '.join(sorted({f for x in cal or [] for f in x.get('legs_flaws', [])}))[:300]}\n",
                 "| set | armour+leg checks | legs | leg flaws |", "|---|---|---|---|"]
        print("CALIBRATION legs", cal_l, "median", bar, flush=True)
        lines[-2:] = ["| set | armour+leg checks | piece | scores | flaws |", "|---|---|---|---|---|"]
        for s, r in allres.items():
            ao = achecks.get(s, [])
            for piece in ("legs", "boots", "amulet"):
                v = sorted(x.get(piece) or 0 for x in r)
                med = statistics.median(v)
                nfl = statistics.median(len(x.get(piece + "_flaws", [])) for x in r)
                good = bar is not None and med >= max(9, bar) and nfl == 0 and ao.count("FAIL") == 0
                fl = "; ".join(sorted({f for x in r for f in x.get(piece + "_flaws", [])}))[:400]
                lines.append(f"| {s} | {ao.count('PASS')}/{len(ao)} | {piece} | {v} med {med} {'PASS' if good else 'fail'} | {fl} |")
                print("JUDGE", s, piece, v, "med", med, "PASS" if good else "fail", fl, flush=True)
        allres["Calibration"] = cal
        with open(os.path.join(OUT, "cycles.md"), "a", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
        json.dump(allres, open(os.path.join(OUT, re.sub(r'[<>:"/\\|?*]', "_", label) + ".json"), "w"), indent=1)
        sys.exit(0)
    cal_scores = sorted(x.get(k, 0) for x in cal for k in ("head", "armor")) if cal else []
    cal_med = statistics.median(cal_scores) if cal else None
    lines.insert(1, f"Calibration (known-perfect gear, head + armour, 5 runs): {cal_scores} median {cal_med}; "
                    f"pass = median >= calibration median, no fit flaw in the median run, number checks all pass. "
                    f"Calibration flaws named: {'; '.join(sorted({f for x in cal or [] for k in ('head', 'armor') for f in x.get(k + '_flaws', [])}))[:300]}\n")
    # (2026-12-14) bracers against the calibration's own box sleeves
    cal_b = sorted(x.get("bracers") or 0 for x in cal) if cal else []
    cal_bmed = statistics.median(cal_b) if cal_b else None
    cal_s = sorted(x.get("shoulders") or 0 for x in cal) if cal else []
    cal_smed = statistics.median(cal_s) if cal_s else None
    lines.insert(2, f"Calibration bracers (box sleeves, 5 runs): {cal_b} median {cal_bmed}; shoulders (box caps): {cal_s} median {cal_smed}\n")
    print("CALIBRATION", cal_scores, "median", cal_med, "bracers", cal_b, "shoulders", cal_s, flush=True)
    for s, r in allres.items():
        ok = checks.get(s, [])
        cs = "%d/%d" % (ok.count("PASS"), len(ok))
        ao = achecks.get(s, [])
        acs = "%d/%d" % (ao.count("PASS"), len(ao))
        def verdict(k, nums_ok=True):
            v = sorted(x.get(k) or 0 for x in r)
            if k in ("bracers", "shoulders") and not any(x.get(k) for x in r):
                return "-"   # (2026-12-14: a set without bracers yet)
            med = statistics.median(v)
            nfl = statistics.median(len(x.get(k + "_flaws", [])) for x in r)
            bar = cal_bmed if k == "bracers" else cal_smed if k == "shoulders" else cal_med
            good = bar is not None and med >= bar and nfl == 0 and nums_ok
            return f"{v} med {med} {'PASS' if good else 'fail'}"
        sc = {"head": verdict("head", ok.count("FAIL") == 0), "armor": verdict("armor", ao.count("FAIL") == 0),
              "weapon": verdict("weapon"), "bracers": verdict("bracers", ao.count("FAIL") == 0),
              "shoulders": verdict("shoulders", ao.count("FAIL") == 0)}
        fl = lambda k: "; ".join(sorted({f for x in r for f in x.get(k + "_flaws", [])}))[:300]
        lines.append(f"| {s} | {cs} | {acs} | {sc['head']} | {sc['armor']} | {sc['weapon']} | {sc['bracers']} | {sc['shoulders']} | {fl('head')} | {fl('armor')} | {fl('bracers')} | {fl('shoulders')} |")
        print("JUDGE", s, cs, acs, json.dumps(sc), "model", r[0]["model"], flush=True)
    allres["Calibration"] = cal
    with open(os.path.join(OUT, "cycles.md"), "a", encoding="utf-8") as f:
        if os.path.getsize(os.path.join(OUT, "cycles.md")) == 0 if os.path.exists(os.path.join(OUT, "cycles.md")) else True:
            pass
        f.write("\n".join(lines) + "\n")
    json.dump(allres, open(os.path.join(OUT, re.sub(r'[<>:"/\\|?*]', "_", label) + ".json"), "w"), indent=1)
    print("WROTE", os.path.join(OUT, "cycles.md"))
