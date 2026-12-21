"""Astra as a hands-on art helper for the towers (Lemp 2026-11-29: "use the Codex Astra 6.2 model to help on the visual
work, it's graphically much stronger"). Per tower level it gets the concept painting, the 16-frame turntable, the phone
view at the run camera, an optional render of the current change, and a COPY of the Blender builder (the kind's
tower_<kind>_detail.py, tower_kit.py, sculpt.py, the level's params), which it may edit in a scratch folder. Its answer
and the diff of its edits come back; nothing reaches the repo until it is applied by hand and passes the gates.
  python scripts/tower_astra.py level <kind> <level> <scratch dir> "<what the change is about>" [extra picture ...]
  python scripts/tower_astra.py tower <kind> <scratch dir> "<what the change is about>"   (all three levels)
  python scripts/tower_astra.py wins <scratch dir>        (the three biggest visual wins across towers and shots)
The model is passed per call (ASTRA_MODEL, default gpt-6.3-astra); Lemp's Codex login and settings are not touched."""
import difflib
import glob
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from tower_judge import codex  # noqa: E402

MODEL = os.environ.get("ASTRA_MODEL", "gpt-6.3-astra")   # (2026-12-19: gpt-6.3-astra answers on this login; 2026-11-29: gpt-6.2-astra is refused on Lemp's ChatGPT login, "not supported when using Codex with a ChatGPT account"; gpt-6-astra is the Astra it has)
REVIEW = os.path.join(ROOT, "reviews", "towers", "review")
NAMES = {"ranger": "Ranger (archer) tower", "ballista": "Ballista", "storm": "Storm Obelisk", "flame": "Flame Cannon", "frost": "Frost Crystal"}

LEVEL_PROMPT = """You are a senior 3D art director for stylised, hand-painted tower defence games (Kingdom Rush, the best
Roblox games), helping make our {name} level {level} read beautifully for a kid playing on a PHONE.

Pictures, in order: 1 the concept painting (the target); 2 a 16-frame turntable of the current painted model;
3 the in-game phone view at the run camera (the tower is small, the camera looks down at about 45 degrees);
{extra_note}
In this folder is a copy of the Blender builder that makes the model: tower_{kind}_detail.py (the tower), tower_kit.py
and sculpt.py (shared helpers), params/tower_{kind}_l{level}.json (its numbers). After building, a separate step paints
the model from the painting, so shape and proportions are what you control here; you can also set base colours.

The change we are working on now: {about}

Do this:
1. Say in plain words what keeps level {level} from reading like the painting at phone size (top 3, most important first).
2. Make concrete changes in tower_{kind}_detail.py and/or the params json IN THIS FOLDER (only level {level}'s code
   paths; keep other levels unchanged; keep any LAYOUT gate passing; keep the script runnable in Blender 5.2 with the
   same command line). Prefer few, bold, clearly visible changes over many small tweaks. Do not touch tower_kit.py or
   sculpt.py.
3. For each change, give the number we can measure afterwards (for example: limb thickness in studs, share of the
   face height, pixels at a 720p phone frame where 1 stud is about 26 px at the tower).
Answer in under 350 words."""

TOWER_PROMPT = """You are a senior 3D art director for stylised, hand-painted tower defence games (Kingdom Rush, the best
Roblox games), helping make our {name} read beautifully for a kid playing on a PHONE.

Pictures, in order, for level 1, then level 2, then level 3: the concept painting (the target), a 16-frame turntable of
the current painted model, and the in-game phone view at the run camera (small tower, camera looking down ~32 degrees).
In this folder is a copy of the Blender builder: tower_{kind}_detail.py (all three levels), tower_kit.py and sculpt.py
(shared helpers, do not edit), params/tower_{kind}_l1..3.json, and feature_px.py (do not edit). After building, a
separate step paints the model from the painting; the base colours you set guide that paint and the shading.

The change we are working on now: {about}

Do this:
1. In plain words, per level, what in the colours keeps it from reading at phone size (most important first).
2. Make the changes in tower_{kind}_detail.py and/or the params (all three levels may change; keep every LAYOUT gate
   passing; keep the script runnable in Blender 5.2 with the same command line: -- <out.fbx> <level>). Keep every part at
   least as big and solid as now (a judge rejected edits that made bodies thinner or more broken up).
3. Give the numbers we can measure afterwards.
Answer in under 350 words."""

WINS_PROMPT = """You are a senior art director for stylised tower defence games, judging our Roblox game's five towers
(Ranger, Ballista, Storm Obelisk, Flame Cannon, Frost Crystal; three levels each) and their shooting effects, for a kid
playing on a PHONE. The pictures are, per tower, its concept painting and the in-game phone view of each level, then one strip per tower of its level 3 shot from wind-up to impact; the
ratings file gives an outside judge's per-part scores (1-10). Today the towers rate about 4-6 of 10.

Give the THREE changes that would raise the towers (and their shots) the most toward 9 of 10 on a phone, biggest
first. For each: what to change, why it matters at phone size, and a number we can measure before and after (for
example: silhouette contrast dE against the ground, smallest part in pixels at 720p, share of bright pixels, frames of
anticipation before a shot). Plain English, under 300 words."""


def copy_builder(kind, level, work):
    os.makedirs(os.path.join(work, "params"), exist_ok=True)
    blender = os.path.join(ROOT, "art", "blender")
    for f in (f"tower_{kind}_detail.py", "tower_kit.py", "sculpt.py", "feature_px.py"):
        shutil.copy(os.path.join(blender, f), os.path.join(work, f))
    shutil.copy(os.path.join(blender, "params", f"tower_{kind}_l{level}.json"), os.path.join(work, "params"))


def diff(kind, level, work):
    out = []
    blender = os.path.join(ROOT, "art", "blender")
    for rel in (f"tower_{kind}_detail.py", os.path.join("params", f"tower_{kind}_l{level}.json")):
        a = open(os.path.join(blender, rel), encoding="utf-8").read().splitlines(keepends=True)
        b = open(os.path.join(work, rel), encoding="utf-8").read().splitlines(keepends=True)
        out += difflib.unified_diff(a, b, "repo/" + rel, "astra/" + rel)
    return "".join(out)


def main():
    mode = sys.argv[1]
    if mode == "level":
        kind, level, work, about = sys.argv[2], int(sys.argv[3]), os.path.abspath(sys.argv[4]), sys.argv[5]
        extra = sys.argv[6:]
        copy_builder(kind, level, work)
        imgs = [os.path.join(ROOT, "art", "ref3d", f"tower_{kind}_l{level}.png"),
                os.path.join(REVIEW, f"{kind}_l{level}_turntable16.png"),
                os.path.join(REVIEW, f"{kind}_l{level}_in_game_phone.png")] + extra
        note = "".join(f"{4 + i} a render of our newest change from the painting's angle (not yet painted in game);\n" for i in range(len(extra)))
        who, ans = codex(LEVEL_PROMPT.format(name=NAMES[kind], kind=kind, level=level, about=about, extra_note=note),
                         imgs, model=MODEL, cwd=work, sandbox="workspace-write")
        d = diff(kind, level, work)
        open(os.path.join(work, "astra_answer.md"), "w", encoding="utf-8").write(f"{who}\n\n{ans.strip()}\n")
        open(os.path.join(work, "astra.diff"), "w", encoding="utf-8").write(d)
        print(f"{who}\n\n{ans.strip()}\n\nDIFF {len(d.splitlines())} lines -> {os.path.join(work, 'astra.diff')}")
    elif mode == "tower":   # (2026-11-29, Astra point 2: one change across all three levels)
        kind, work, about = sys.argv[2], os.path.abspath(sys.argv[3]), sys.argv[4]
        for lv in (1, 2, 3):
            copy_builder(kind, lv, work)
        imgs = []
        for lv in (1, 2, 3):
            imgs += [os.path.join(ROOT, "art", "ref3d", f"tower_{kind}_l{lv}.png"), os.path.join(REVIEW, f"{kind}_l{lv}_turntable16.png"),
                     os.path.join(REVIEW, f"{kind}_l{lv}_in_game_phone.png")]
        who, ans = codex(TOWER_PROMPT.format(name=NAMES[kind], kind=kind, about=about), imgs, model=MODEL, cwd=work, sandbox="workspace-write")
        d = "".join(diff(kind, lv, work) if lv == 1 else "".join(difflib.unified_diff(
            open(os.path.join(ROOT, "art", "blender", "params", f"tower_{kind}_l{lv}.json"), encoding="utf-8").read().splitlines(keepends=True),
            open(os.path.join(work, "params", f"tower_{kind}_l{lv}.json"), encoding="utf-8").read().splitlines(keepends=True),
            f"repo/params/tower_{kind}_l{lv}.json", f"astra/params/tower_{kind}_l{lv}.json")) for lv in (1, 2, 3))
        open(os.path.join(work, "astra_answer.md"), "w", encoding="utf-8").write(f"{who}\n\n{ans.strip()}\n")
        open(os.path.join(work, "astra.diff"), "w", encoding="utf-8").write(d)
        print(f"{who}\n\n{ans.strip()}\n\nDIFF {len(d.splitlines())} lines")
    elif mode == "wins":
        work = os.path.abspath(sys.argv[2])
        os.makedirs(work, exist_ok=True)
        shutil.copy(os.path.join(REVIEW, "scores.md"), os.path.join(work, "scores.md"))
        imgs = []
        for kind in NAMES:
            imgs.append(os.path.join(ROOT, "art", "ref3d", f"tower_{kind}_l3.png"))
            imgs += [os.path.join(REVIEW, f"{kind}_l{lv}_in_game_phone.png") for lv in (1, 2, 3)]
        imgs += [os.path.join(ROOT, "reviews", "towers", "shots", f"{k}_l3_strip.png") for k in ("ranger", "ballista", "storm", "flame", "frost") if os.path.exists(os.path.join(ROOT, "reviews", "towers", "shots", f"{k}_l3_strip.png"))]
        who, ans = codex(WINS_PROMPT + "\nThe ratings are in scores.md in this folder.", imgs, model=MODEL, cwd=work)
        open(os.path.join(work, "astra_wins.md"), "w", encoding="utf-8").write(f"{who}\n\n{ans.strip()}\n")
        print(f"{who}\n\n{ans.strip()}")


if __name__ == "__main__":
    main()
