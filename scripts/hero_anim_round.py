"""The pose-match loop for hero moves (Lemp 2026-12-13, workflow A): Codex paints the target key poses, Studio renders
the move (scripts/hero_pose.py), Codex judges blind, the numbers in src/shared/HeroMoves.luau are tuned until every move
scores 9 or more.

  python scripts/hero_anim_round.py target <dir> <ref.png>      paints <dir>/target_<move>.png per move (ref: a side frame)
  python scripts/hero_anim_round.py judge  <dir> <capture dir> <label>    scores every move, appends to <dir>/scores.md
  python scripts/hero_anim_round.py ab     <dir> <capture A> <capture B> <label>   blind A/B per move
  python scripts/hero_anim_round.py sheet  <dir> <before dir> <now dir> <label>   target | before | now per move

Codex model and effort come from art/tripo/pipeline.py (the judge: gpt-6.3-astra, medium); every score line names the model.
"""
import json
import os
import re
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "art", "tripo"))
import pipeline  # noqa: E402

SWORD = {
    "slashRight": "combo hit 1: a forehand cut from high over the right shoulder diagonally down across the body to the "
                  "left hip, with a lunge step",
    "slashLeft": "combo hit 2: a backhand cut from the left hip back across the body to the right, low to high, with a "
                 "lunge step",
    "chop": "combo hit 3, the finisher: both hands on the hilt, sword raised high over the head, then a heavy overhead "
            "chop straight down in front with a deep crouch and lunge",
}

# the other heroes (--hero <id>): what each move is, for the painter and the judge
HEROES = {
    "Swordmaster": (SWORD, "a long sword in the right hand"),
    "RuneMage": ({
        "cast": "basic attack 1: the staff (held in the right hand) thrusts forward and its glowing head points straight "
                "at the enemy in front, the free left hand pushes the spell after it, a small step in",
        "castLeft": "basic attack 2: the left hand thrusts a spell forward at the enemy in front while the staff (right "
                    "hand) swings back for balance, a small step in",
        "raise": "Frost Nova: a crouch, then both arms and the staff rise high over the head and hold there while frost "
                 "bursts out around the mage",
        "slam": "Meteor: the staff raised high in both hands, then slammed down to the ground in front, bending at the "
                "waist, calling a meteor onto the spot",
    }, "a long magic staff with a glowing gem head in the right hand"),
    "BeastHunter": ({
        "shoot": "basic attack: the bow (in the LEFT hand) held out straight towards the enemy in front, the right hand "
                 "draws the string back to the cheek, then lets go; the arrow leaves from the bow",
        "cast": "Net throw: an overhand throw with the right arm, stepping in, throwing a rope net far forward",
        "raise": "Wolf call: a crouch, then both arms raised high, calling the wolf companion, then back to ready",
    }, "a wooden hunting bow in the left hand"),
}
HERO = sys.argv[sys.argv.index("--hero") + 1] if "--hero" in sys.argv else "Swordmaster"
MOVES, WEAPON = HEROES[HERO]

TARGET = """Picture 1 is a frame from our Roblox game: our hero (a chunky blocky Roblox R15 avatar body). Keep exactly
that character and body proportions, give him {weapon}, and paint him from a
three-quarter front view from his front right, camera slightly above chest height, whole body in frame.

Use your image generation tool to paint ONE wide image (3:1) with FOUR panels in a row, left to right, showing the key
poses an expert animator would give this move: {what}.
  panel 1 WIND-UP (anticipation: the body coils away from the action, weight on the back foot)
  panel 2 CONTACT / RELEASE (the strike lands, or the spell or arrow leaves, the body committed into it)
  panel 3 FOLLOW-THROUGH (the motion carried on past that moment, arms extended)
  panel 4 RECOVERY (back towards a ready stance, knees soft)
Rules: the same blocky Roblox R15 body in every panel (no muscles, no realistic anatomy, block limbs with elbows and
knees), both feet planted on the same ground line in every panel (no sliding, no jumping), strong clear silhouettes and
a strong line of action that read on a small phone screen, the weapon's path easy to see, no motion blur, no effects, no
text or numbers, plain light grey background, painterly soft shading in a friendly fantasy style.
Save the image as {name}.png in the current folder. Reply only with the file path."""

JUDGE = """You judge a hero move animation in a Roblox game for 9-13 year olds played on phones.
Picture 1: the TARGET key poses for the move (wind-up, contact, follow-through, recovery), painted by an animator.
Picture 2: frames of the game's move, three-quarter front view, the time after the button press above each frame.
Picture 3: the same frames from the game's own camera, cropped from a phone screen (844x390).
The move is: {what}. In the game the hit or the shot happens at once, so the key moment must come within about 0.07 s
of the press (a big finisher may take 0.10 s); the frames after it are the freeze, the follow-through and the recovery.

Score the GAME's move (pictures 2 and 3) 1-10 on each, where 9 means it would pass a top Roblox studio's review:
  readability: on the phone camera the attack reads at a glance (clear silhouette, clear sword line)
  weight: anticipation and commitment, the body drives the move (hips, lunge, knees), not just the arm
  arc: the weapon travels a clean, readable path that matches the move described (a staff or bow points where the
       spell or arrow goes)
  settle: follow-through then a recovery that settles without snapping or stiffness
  match: how closely the key poses match the target poses in picture 1
Then list the 3 most important fixes as concrete body-part changes (which frame, which joint, which direction, roughly
how many degrees), as an animator would give notes.
Reply with JSON only: {{"readability": n, "weight": n, "arc": n, "settle": n, "match": n, "fixes": ["...", "...", "..."]}}"""


def target(d, ref):
    os.makedirs(d, exist_ok=True)
    for move, what in MOVES.items():
        out = os.path.join(d, "target_%s.png" % move)
        if os.path.exists(out):
            continue
        refs = [ref % move] if "%s" in ref else [ref]
        model = pipeline.codex_image(TARGET.format(what=what, weapon=WEAPON, name="target_" + move), refs, out, d)
        with open(os.path.join(d, "scores.md"), "a", encoding="utf-8") as f:
            f.write("- %s target strip for %s painted by %s (effort %s)\n" % (time.strftime("%Y-%m-%d %H:%M"), move, model, pipeline.EFFORT))
        print(move, "target by", model)


def judge(d, cap, label):
    rows = {}
    for move, what in MOVES.items():
        imgs = [os.path.join(d, "target_%s.png" % move), os.path.join(cap, "strip_front_%s.png" % move),
                os.path.join(cap, "strip_game_%s.png" % move)]
        model, text = pipeline.codex_text(JUDGE.format(what=what), imgs, pipeline.JUDGE_MODEL)
        m = re.search(r"\{.*\}", text, re.S)
        got = json.loads(m.group(0)) if m else {"raw": text}
        rows[move] = (model, got)
        print(move, model, json.dumps(got)[:600])
    with open(os.path.join(d, "scores.md"), "a", encoding="utf-8") as f:
        f.write("\n## %s (%s)\n\n| move | readability | weight | arc | settle | match | lowest |\n|---|---|---|---|---|---|---|\n" % (label, time.strftime("%Y-%m-%d %H:%M")))
        for move, (model, g) in rows.items():
            keys = ["readability", "weight", "arc", "settle", "match"]
            vals = [g.get(k, "?") for k in keys]
            low = min([v for v in vals if isinstance(v, (int, float))] or [0])
            f.write("| %s | %s | %s |\n" % (move, " | ".join(str(v) for v in vals), low))
        f.write("\nJudge: %s, effort %s, blind (not told which version it sees).\n\nFixes asked for:\n" % (rows[next(iter(rows))][0], pipeline.EFFORT))
        for move, (model, g) in rows.items():
            for fix in g.get("fixes", []):
                f.write("- %s: %s\n" % (move, fix))
    json.dump({k: v[1] for k, v in rows.items()}, open(os.path.join(d, "judge_%s.json" % label), "w"), indent=1)


AB = """You compare two versions of a hero move animation in a Roblox game for 9-13 year olds played on phones.
Picture 1: the TARGET key poses for the move, painted by an animator. The move is: {what}.
Pictures 2 and 3: version X, three-quarter front view and the game's own phone camera (time after the press above
each frame). Pictures 4 and 5: version Y, the same views.
For each of readability, weight, arc, settle and match-to-target say which version is better (X, Y or same), then
give an overall pick and one sentence why.
Reply with JSON only: {{"readability": "X|Y|same", "weight": "...", "arc": "...", "settle": "...", "match": "...",
"overall": "X|Y|same", "why": "..."}}"""


def ab(d, a_dir, b_dir, label):
    """blind A/B: which of two captures is better per move (the order is shuffled; the log says which was which)"""
    import random
    lines = []
    for move, what in MOVES.items():
        pair = [("A", a_dir), ("B", b_dir)]
        random.shuffle(pair)
        imgs = [os.path.join(d, "target_%s.png" % move)]
        for _, cap in pair:
            imgs += [os.path.join(cap, "strip_front_%s.png" % move), os.path.join(cap, "strip_game_%s.png" % move)]
        model, text = pipeline.codex_text(AB.format(what=what), imgs, pipeline.JUDGE_MODEL)
        m = re.search(r"\{.*\}", text, re.S)
        g = json.loads(m.group(0)) if m else {"raw": text}
        name = {"X": pair[0][0], "Y": pair[1][0], "same": "same"}
        picks = {k: name.get(v, v) for k, v in g.items() if k != "why"}
        lines.append("| %s | %s | %s | %s | %s | %s | **%s** | %s |" % (move, picks.get("readability"), picks.get("weight"),
                     picks.get("arc"), picks.get("settle"), picks.get("match"), picks.get("overall"), g.get("why", "")))
        print(move, picks, g.get("why", "")[:200])
    with open(os.path.join(d, "scores.md"), "a", encoding="utf-8") as f:
        f.write("\n## %s (%s): blind A/B, A = %s, B = %s\n\n| move | readability | weight | arc | settle | match | overall | why |\n"
                "|---|---|---|---|---|---|---|---|\n" % (label, time.strftime("%Y-%m-%d %H:%M"), os.path.basename(a_dir), os.path.basename(b_dir)))
        f.write("\n".join(lines) + "\n\nJudge: %s, effort %s; the order X/Y was shuffled per move.\n" % (pipeline.JUDGE_MODEL, pipeline.EFFORT))


def sheet(d, before, now, label):
    from PIL import Image, ImageDraw, ImageFont
    font = ImageFont.truetype("arialbd.ttf", 26)
    for view in ("front", "game"):
        blocks = []
        for move in MOVES:
            rows = [("TARGET (Codex key poses)", os.path.join(d, "target_%s.png" % move)),
                    ("BEFORE", os.path.join(before, "strip_%s_%s.png" % (view, move))),
                    ("NOW: " + label, os.path.join(now, "strip_%s_%s.png" % (view, move)))]
            ims = [(t, Image.open(p).convert("RGB")) for t, p in rows if os.path.exists(p)]
            w = max(im.width for _, im in ims)
            ims = [(t, im.resize((w, int(im.height * w / im.width)))) for t, im in ims]
            h = sum(im.height + 40 for _, im in ims) + 50
            b = Image.new("RGB", (w + 20, h), (18, 18, 22))
            dr = ImageDraw.Draw(b)
            dr.text((10, 8), move, fill=(255, 215, 120), font=font)
            y = 50
            for t, im in ims:
                dr.text((10, y + 4), t, fill=(230, 230, 230), font=font)
                b.paste(im, (10, y + 36))
                y += im.height + 40
            blocks.append(b)
        W = max(b.width for b in blocks)
        out = Image.new("RGB", (W, sum(b.height for b in blocks)), (18, 18, 22))
        y = 0
        for b in blocks:
            out.paste(b, (0, y))
            y += b.height
        out.save(os.path.join(d, "compare_%s_%s.jpg" % (view, label)), quality=88)
    print("sheets in", d)


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "target":
        target(os.path.abspath(sys.argv[2]), os.path.abspath(sys.argv[3]))
    elif cmd == "judge":
        judge(os.path.abspath(sys.argv[2]), os.path.abspath(sys.argv[3]), sys.argv[4])
    elif cmd == "ab":
        ab(os.path.abspath(sys.argv[2]), os.path.abspath(sys.argv[3]), os.path.abspath(sys.argv[4]), sys.argv[5])
    elif cmd == "sheet":
        sheet(os.path.abspath(sys.argv[2]), os.path.abspath(sys.argv[3]), os.path.abspath(sys.argv[4]), sys.argv[5])
