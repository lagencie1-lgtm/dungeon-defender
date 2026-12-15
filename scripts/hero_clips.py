"""Keyframed hero clips (rounds 4-5): every joint keyed on its own times, written out as Luau data.

The source of the clips is this file. `python scripts/hero_clips.py export` writes src/shared/HeroClips.luau (baked
data, no animation upload), which HeroMoves merges over its own clips. `scripts/clip_preview.py` draws them.

A track key is (t, x, y, z) in degrees for a joint, in HeroMoves' signs (shoulder forward = +x, arm out to the side =
+z for the right arm, -z for the left; elbow bend = +x; waist/root twist to the hero's left = +y; root lean forward = -x),
or (t, value) in studs for Drop / Push / Shift. A key ending in "flat" stops there (an extreme: the curve does not run
through it). Between keys the curve is smooth (each key's slope from its neighbours), so a key between two extremes
makes an arc. The clip ends in its EndsIn stance at Length.

How the clips are keyed (the 6A animation notes): the hips lead, then chest, shoulder, elbow and wrist each a frame
later (overlap); the wind-up is an extreme held a frame; the strike reaches the target at ContactAt; the follow-through
carries past it and drifts instead of freezing; the recovery overshoots the stance a little and settles.
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "src", "shared", "HeroClips.luau")
F = "flat"

CLIPS = {}

# --- Swordmaster combo 1: a forehand cut from high right down across to the left hip --------------------------------
CLIPS["slashRight"] = dict(
    EndsIn="Swordmaster", ContactAt=0.07, Length=0.6,
    Shudder=dict(From=0.07, To=0.13, Joint="RShoulder", Deg=4),
    Tracks=dict(
        # the step: the front (left) foot lifts, lands before the hit, holds, and steps home
        LStep=[(0.012, 0, 0, 0.035, F), (0.03, 0.3, -0.04, 0.22), (0.048, 0.75, -0.1, 0.035, F), (0.06, 0.75, -0.1, 0, F), (0.36, 0.75, -0.1, 0, F), (0.372, 0.75, -0.1, 0.035, F), (0.43, 0.375, -0.05, 0.176), (0.488, 0, 0, 0.03, F), (0.5, 0, 0, 0, F)],
        RPivot=[(0.07, 28, F), (0.36, 28, F), (0.5, 0, F)],
        # the hips: coil right, then drive left first (they lead the arm by a frame)
        Root=[(0.03, -2, -24, 0, F), (0.055, -12, 6, 0), (0.07, -17, 15, 0), (0.13, -15, 16, 0), (0.28, -8, 12, 0),
              (0.45, -4, 15, 0)],
        Drop=[(0.03, 0.18, F), (0.06, 0.5), (0.075, 0.6, F), (0.14, 0.56), (0.3, 0.48), (0.37, 0.44), (0.5, 0.18)],
        Push=[(0.03, 0.0), (0.07, 0.8, F), (0.14, 0.76), (0.3, 0.66), (0.37, 0.6), (0.5, 0.05)],
        Shift=[(0.03, 0.0), (0.07, 0.16, F), (0.14, 0.15), (0.3, 0.08)],
        # the chest follows the hips a frame later and turns further through
        Waist=[(0.035, 2, -44, 0, F), (0.06, -4, -2, 0), (0.075, -6, 18, 0), (0.13, -5, 25, 0), (0.27, -4, 27, 0),
               (0.45, -1, -2, 0)],
        # the head stays on the target
        Neck=[(0.035, 0, 26, 0, F), (0.07, 0, -8, 0), (0.27, 0, -15, 0), (0.45, 0, -8, 0)],
        # the arm: hilt high beside the ear, an arc out in front at shoulder height, then down across to the left hip
        RShoulder=[(0.035, 172, 0, 92, F), (0.055, 112, 0, 14), (0.07, 45, 0, -55), (0.1, 34, 0, -62), (0.14, 27, 0, -60),
                   (0.26, 18, 0, -55), (0.4, 24, 0, -6), (0.5, 33, 0, 15)],
        RElbow=[(0.035, 68, 0, 0, F), (0.06, 18, 0, 0), (0.075, 4, 0, 0, F), (0.14, 8, 0, 0), (0.26, 14, 0, 0),
                (0.42, 52, 0, 0), (0.5, 64, 0, 0)],
        # the wrist trails and whips through last
        RWrist=[(0.04, -55, 0, 0, F), (0.065, -68, 18, 0), (0.08, -78, 44, 0), (0.13, -80, 48, 0), (0.26, -80, 50, 0),
                (0.45, -18, 8, 0)],
        LShoulder=[(0.035, 38, 0, -25, F), (0.07, -36, 0, -25), (0.14, -30, 0, -22), (0.26, -25, 0, -20), (0.45, 6, 0, -16)],
        LElbow=[(0.035, 56, 0, 0), (0.07, 24, 0, 0), (0.26, 20, 0, 0), (0.45, 36, 0, 0)],
    ),
)

# --- combo 2: a backhand from low left rising across to high right ----------------------------------------------------
CLIPS["slashLeft"] = dict(
    EndsIn="Swordmaster", ContactAt=0.07, Length=0.6,
    Shudder=dict(From=0.07, To=0.13, Joint="RShoulder", Deg=4),
    Tracks=dict(
        # the step: the back (right) foot steps forward and out to the right, under the cut (the judge, round 5.1);
        # the left heel turns on the spot
        RStep=[(0.012, 0, 0, 0.035, F), (0.03, 0.24, 0.16, 0.2), (0.048, 0.6, 0.4, 0.035, F), (0.06, 0.6, 0.4, 0, F),
               (0.36, 0.6, 0.4, 0, F), (0.372, 0.6, 0.4, 0.035, F), (0.43, 0.3, 0.2, 0.17), (0.488, 0, 0, 0.03, F),
               (0.5, 0, 0, 0, F)],
        LPivot=[(0.07, -25, F), (0.36, -25, F), (0.5, 0, F)],
        Root=[(0.03, -3, 30, 0, F), (0.055, -12, -12, 0), (0.07, -16, -28, 0), (0.13, -14, -28, 0), (0.2, -8, -21, 0),
              (0.34, -5, -4, 0), (0.48, -4, 16, 0)],
        Drop=[(0.03, 0.28, F), (0.06, 0.54), (0.075, 0.64, F), (0.14, 0.58), (0.25, 0.46), (0.37, 0.42), (0.5, 0.2)],
        Push=[(0.03, 0.0), (0.07, 0.72, F), (0.14, 0.68), (0.25, 0.62), (0.37, 0.56), (0.5, 0.04)],
        Shift=[(0.03, 0.0), (0.07, 0.34, F), (0.14, 0.32), (0.3, 0.22), (0.45, 0.06)],
        Waist=[(0.035, 0, 36, 0, F), (0.06, -4, -14, 0), (0.075, -6, -42, 0), (0.13, -5, -46, 0), (0.2, -4, -50, 0),
               (0.34, -2, -14, 0), (0.48, 0, -10, 0)],
        Neck=[(0.035, 0, -17, 0, F), (0.07, 0, 24, 0), (0.2, 0, 26, 0), (0.34, 0, 6, 0)],
        # hand low at the left hip, the blade down; then the fist sweeps up in front of the chest and out to the right
        RShoulder=[(0.035, 35, 0, -56, F), (0.055, 58, 0, -5), (0.07, 76, 0, 44), (0.1, 84, 0, 64), (0.2, 70, 0, 60),
                   (0.34, 42, 0, 28), (0.48, 26, 0, 8)],
        RElbow=[(0.035, 42, 0, 0, F), (0.06, 14, 0, 0), (0.075, 5, 0, 0, F), (0.2, 28, 0, 0), (0.34, 52, 0, 0),
                (0.48, 66, 0, 0)],
        RWrist=[(0.04, -100, 30, 0, F), (0.065, -60, 5, 0), (0.08, -38, -12, 0), (0.2, -34, -22, 0), (0.36, -2, 0, 0)],
        LShoulder=[(0.035, -10, 0, -25, F), (0.07, 30, 0, -40), (0.2, 26, 0, -36), (0.4, 18, 0, -18)],
        LElbow=[(0.035, 20, 0, 0), (0.07, 30, 0, 0), (0.4, 38, 0, 0)],
    ),
)

# --- combo 3: the finisher, an overhead chop with both hands (lands at 0.10 s, Lemp 2026-12-13) -----------------------
CLIPS["chop"] = dict(
    EndsIn="Swordmaster", ContactAt=0.095, ContactBy=0.1, Length=0.75, TwoHand=True,
    Shudder=dict(From=0.095, To=0.19, Joint="RShoulder", Deg=5),
    Tracks=dict(
        # the step: the front (left) foot lifts, lands before the hit, holds, and steps home
        LStep=[(0.012, 0, 0, 0.035, F), (0.0425, 0.38, 0, 0.3), (0.073, 0.95, 0, 0.035, F), (0.085, 0.95, 0, 0, F), (0.38, 0.95, 0, 0, F), (0.392, 0.95, 0, 0.035, F), (0.465, 0.475, 0, 0.22), (0.528, 0, 0, 0.03, F), (0.54, 0, 0, 0, F)],
        RPivot=[(0.095, 12, F), (0.38, 12, F), (0.54, 0, F)],
        # up on the back foot, leaning back; then the hips drop and drive forward before the arms come down
        Root=[(0.05, 9, 0, 0, F), (0.08, -10, 0, 0), (0.095, -21, 0, 0), (0.2, -20, 0, 0), (0.34, -18, 0, 0),
              (0.5, -9, 8, 0), (0.62, -3, 15, 0)],
        Drop=[(0.05, 0.0, F), (0.08, 0.36), (0.1, 0.52, F), (0.2, 0.5), (0.34, 0.48), (0.39, 0.46), (0.54, 0.32), (0.66, 0.22)],
        Push=[(0.05, -0.05, F), (0.095, 0.82, F), (0.2, 0.8), (0.34, 0.76), (0.39, 0.72), (0.54, 0.3), (0.66, 0.14)],
        Shift=[(0.05, 0.0), (0.095, 0.25, F), (0.34, 0.24), (0.55, 0.08)],
        Waist=[(0.055, 12, -8, 0, F), (0.085, -4, -3, 0), (0.1, -15, 0, 0), (0.2, -14, 0, 0), (0.34, -12, 0, 0),
               (0.55, -4, -6, 0)],
        Neck=[(0.055, 3, 0, 0, F), (0.095, 14, 0, 0), (0.34, 10, 0, 0), (0.55, 2, -4, 0)],
        # the sword over the head pointing back, then down the centre line, then on below level
        RShoulder=[(0.06, 172, 0, 10, F), (0.08, 135, 0, 2), (0.095, 76, 0, -12), (0.13, 62, 0, -12), (0.2, 52, 0, -11),
                   (0.34, 35, 0, -10), (0.55, 28, 0, 6), (0.65, 32, 0, 13)],
        RElbow=[(0.06, 42, 0, 0, F), (0.085, 14, 0, 0), (0.1, 0, 0, 0, F), (0.34, 2, 0, 0), (0.55, 48, 0, 0),
                (0.65, 64, 0, 0)],
        RWrist=[(0.065, -92, 0, 0, F), (0.09, -40, 0, 0), (0.105, -8, 0, 0), (0.2, -40, 0, 0), (0.34, -80, 0, 0),
                (0.55, -16, 0, 0)],
    ),
)


# --- Rune Mage bolt: the staff loaded high beside the head, then tipped forward like a lance at the target ---------------
CLIPS["cast"] = dict(
    EndsIn="RuneMage", ContactAt=0.07, Length=0.5,
    # the staff arm is aimed (HeroAnim's arm solver): Keys move the aim over time (Up 100 = tipped back over the head)
    Aim=dict(Hand="R", From=0, In=0.02, To=0.42, Out=0.2, Keys=[
        dict(t=0, Reach=0.45, Up=80, Lift=0.7), dict(t=0.035, Reach=0.4, Up=120, Lift=0.9),
        dict(t=0.07, Reach=0.95, Up=0, Lift=0.12), dict(t=0.15, Reach=0.92, Up=-3, Lift=0.12),
        dict(t=0.3, Reach=0.85, Up=5, Lift=0.15)]),
    Tracks=dict(
        # the step: the front (left) foot lifts, lands before the hit, holds, and steps home
        LStep=[(0.012, 0, 0, 0.035, F), (0.03, 0.29, 0, 0.2), (0.048, 0.72, 0, 0.035, F), (0.06, 0.72, 0, 0, F), (0.28, 0.72, 0, 0, F), (0.292, 0.72, 0, 0.035, F), (0.35, 0.36, 0, 0.16), (0.408, 0, 0, 0.03, F), (0.42, 0, 0, 0, F)],
        RPivot=[(0.07, 15, F), (0.28, 15, F), (0.42, 0, F)],
        Root=[(0.03, 4, 24, 0, F), (0.06, -8, -4, 0), (0.075, -16, -10, 0), (0.15, -14, -10, 0), (0.3, -8, -6, 0)],
        Waist=[(0.035, 6, 28, 0, F), (0.065, -4, -6, 0), (0.08, -7, -14, 0), (0.15, -6, -13, 0), (0.3, -2, -5, 0)],
        Neck=[(0.035, 0, -22, 0, F), (0.07, 0, 10, 0), (0.3, 0, 6, 0)],
        Drop=[(0.03, 0.14, F), (0.07, 0.46), (0.08, 0.5, F), (0.15, 0.48), (0.29, 0.4), (0.42, 0.15)],
        Push=[(0.03, 0.0), (0.07, 0.72, F), (0.15, 0.68), (0.29, 0.6), (0.42, 0.12)],
        Shift=[(0.03, 0.0), (0.07, 0.12, F), (0.3, 0.06)],
        # the free hand: drawn back by the chest, then the palm pushed out beside the staff a frame after it
        LShoulder=[(0.035, 50, 0, -10, F), (0.06, 78, 0, -6), (0.08, 90, 0, -4), (0.15, 88, 0, -4), (0.3, 50, 0, -12)],
        LElbow=[(0.035, 90, 0, 0, F), (0.075, 8, 0, 0), (0.15, 6, 0, 0), (0.3, 32, 0, 0)],
        LWrist=[(0.04, -20, 0, 0), (0.08, -62, 0, 0), (0.3, -30, 0, 0)],
    ),
)

# --- Beast Hunter shot: side-on, bow arm out, string to the cheek, let go at 0.07 s, the hand recoils back ---------------
CLIPS["shoot"] = dict(
    EndsIn="BeastHunter", ContactAt=0.07, Length=0.6,
    Aim=dict(Hand="L", From=0, In=0.03, To=0.45, Out=0.15, Reach=1.0, Up=90, Lift=0.45),
    # the string hand is solved to the string until just after the release, then its keys (the recoil) take over
    Draw=dict(Hand="R", From=0, Nock=0.02, Full=0.06, Release=0.07, To=0.13, Out=0.035, Nocked=0.15, Cheek=[0.35, -0.3, 0.15]),
    Tracks=dict(
        # the step: the front (left) foot lifts, lands before the hit, holds, and steps home
        LStep=[(0.012, 0, 0, 0.035, F), (0.025, 0.1, 0, 0.15), (0.038, 0.25, 0, 0.035, F), (0.05, 0.25, 0, 0, F), (0.38, 0.25, 0, 0, F), (0.392, 0.25, 0, 0.035, F), (0.44, 0.125, 0, 0.12), (0.488, 0, 0, 0.03, F), (0.5, 0, 0, 0, F)],
        Root=[(0.035, 0, -30, 0), (0.06, 1, -36, 0), (0.075, 3, -38, 0, F), (0.12, 2, -37, 0), (0.3, 1, -35, 0),
              (0.45, -1, -18, 0)],
        Waist=[(0.04, 0, -20, 0), (0.07, 0, -24, 0), (0.08, 1, -26, 0, F), (0.3, 0, -23, 0), (0.45, 0, -10, 0)],
        Neck=[(0.04, 0, 44, 0), (0.07, 0, 46, 0), (0.3, 0, 44, 0), (0.45, 0, 20, 0)],
        Drop=[(0.04, 0.16), (0.07, 0.22, F), (0.12, 0.2), (0.3, 0.18)],
        Push=[(0.04, 0.12), (0.08, 0.1, F), (0.3, 0.12), (0.39, 0.1), (0.5, 0.0)],
        # the recoil: the string hand flies back past the ear and out, then comes down
        RShoulder=[(0.1, 30, 0, 70), (0.13, 12, 0, 86, F), (0.25, 10, 0, 80), (0.42, 12, 0, 30)],
        RElbow=[(0.1, 95, 0, 0), (0.13, 75, 0, 0, F), (0.25, 70, 0, 0), (0.42, 30, 0, 0)],
    ),
)


def luau_value(v):
    return "{ %s }" % ", ".join(("%g" % x) for x in v)


def luau(name, clip):
    out = ['\t["%s"] = {' % name]
    for k in ("EndsIn",):
        if k in clip:
            out.append('\t\t%s = "%s",' % (k, clip[k]))
    for k in ("ContactAt", "ContactBy", "Length"):
        if k in clip:
            out.append("\t\t%s = %g," % (k, clip[k]))
    for k in ("TwoHand", "NoPlant"):
        if clip.get(k):
            out.append("\t\t%s = true," % k)
    for k in ("Shudder", "Aim", "Draw"):
        if k in clip:
            parts = []
            for kk, vv in clip[k].items():
                if isinstance(vv, str):
                    parts.append('%s = "%s"' % (kk, vv))
                elif isinstance(vv, (list, tuple)):
                    if vv and isinstance(vv[0], dict):
                        parts.append("%s = { %s }" % (kk, ", ".join("{ %s }" % ", ".join("%s = %g" % i for i in d.items()) for d in vv)))
                    else:
                        parts.append("%s = %s" % (kk, luau_value(vv)))
                else:
                    parts.append("%s = %g" % (kk, vv))
            out.append("\t\t%s = { %s }," % (k, ", ".join(parts)))
    out.append("\t\tTracks = {")
    for field, keys in clip["Tracks"].items():
        items = []
        for key in keys:
            flat = key[-1] == F
            nums = key[:-1] if flat else key
            items.append("{ %s%s }" % (", ".join("%g" % x for x in nums), ", flat = true" if flat else ""))
        out.append("\t\t\t%s = { %s }," % (field, ", ".join(items)))
    out.append("\t\t},")
    out.append("\t},")
    return "\n".join(out)


def export():
    lines = ["-- Keyframed hero clips (round 4), BAKED from scripts/hero_clips.py: edit that file and run",
             "-- `python scripts/hero_clips.py export`, not this one. HeroMoves merges these over its own clips.",
             "-- Each joint has its own keys { t, x, y, z } (degrees) or { t, studs } (Drop / Push / Shift); flat = an extreme.",
             "return {"]
    for name, clip in CLIPS.items():
        lines.append(luau(name, clip))
    lines.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", OUT, len(CLIPS), "clips")


if __name__ == "__main__":
    if sys.argv[1:2] == ["export"]:
        export()
