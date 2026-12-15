"""Quick look at a keyframed clip without Studio: the hero's own rig (RIG lines from a `hero_pose.py --rig` capture)
posed with the clip the way HeroAnim does it, drawn as flat-shaded boxes from the capture's 3/4 front view.

    python scripts/clip_preview.py <hero> <clip>[,<clip>...] <out.png>

It is a sketch for keying (no planted-feet solver: the legs reach for the feet with a plain two-bone bend, no idle
animation underneath, no weapon aim). The judge always sees the Studio capture.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import hero_clips  # noqa: E402

STANCE = {
    "Swordmaster": dict(Drop=0.2, Root=(-4, 14, 0), Waist=(0, -8, 0), Neck=(0, -6, 0), RShoulder=(30, 0, 12),
                        RElbow=(60, 0, 0), LShoulder=(20, 0, -16), LElbow=(40, 0, 0)),
    "RuneMage": dict(Drop=0.08, Waist=(3, 0, 0), RShoulder=(22, 0, 6), RElbow=(20, 0, 0), LShoulder=(18, 0, -18),
                     LElbow=(45, 0, 0)),
    "BeastHunter": dict(Drop=0.14, Root=(-3, 8, 0), RShoulder=(10, 0, 6), LShoulder=(20, 0, -8), LElbow=(20, 0, 0)),
}
HOLD = {"RuneMage": dict(RWrist=(90, 0, 0)), "BeastHunter": dict(LWrist=(90, 0, 0))}
JOINTS = ["Root", "Waist", "Neck", "RShoulder", "RElbow", "RWrist", "LShoulder", "LElbow", "LWrist", "RHip", "RKnee",
          "LHip", "LKnee"]
SCALARS = ["Drop", "Push", "Shift"]
NAMES = {"Root": "Root", "Waist": "Waist", "Neck": "Neck", "RightShoulder": "RShoulder", "RightElbow": "RElbow",
         "RightWrist": "RWrist", "LeftShoulder": "LShoulder", "LeftElbow": "LElbow", "LeftWrist": "LWrist"}
STRIP = [0.0, 0.033, 0.067, 0.1, 0.167, 0.267, 0.4, 0.5, 0.6, 0.7]


def cf(c):
    m = np.eye(4)
    m[:3, 3] = c[:3]
    m[:3, :3] = np.array(c[3:]).reshape(3, 3)
    return m


def rot_yxz(v):
    x, y, z = (math.radians(a) for a in v)
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    m = np.eye(4)
    m[:3, :3] = ry @ rx @ rz
    return m


def trans(x, y, z):
    m = np.eye(4)
    m[:3, 3] = (x, y, z)
    return m


def load_rig(hero):
    path = os.path.join(ROOT, "reviews", "anim", "hero_round4", "rig_" + hero, "numbers.txt")
    joints, parts = {}, {}
    for ln in open(path, encoding="utf-8"):
        if ln.startswith("RIG "):
            d = json.loads(ln[4:])
            if d["kind"] == "joint":
                joints[d["name"]] = d
            else:
                parts.setdefault(d["name"], []).append(d)
    return joints, parts


# --- clip sampling, as HeroAnim does it ------------------------------------------------------------------------------
def build(clip, hero):
    stance = STANCE.get(clip.get("EndsIn"), {})
    tracks, length = {}, 0
    for field, keys in clip["Tracks"].items():
        pts = []
        for k in keys:
            flat = k[-1] == hero_clips.F
            nums = k[:-1] if flat else k
            v = np.array([nums[1]]) if field in SCALARS else np.array([nums[1], nums[2] if len(nums) > 2 else 0,
                                                                     nums[3] if len(nums) > 3 else 0], float)
            pts.append((nums[0], v, flat))
            length = max(length, nums[0])
        tracks[field] = sorted(pts, key=lambda p: p[0])
    length = clip.get("Length", length)
    for field in JOINTS + SCALARS:
        fin = stance.get(field)
        fin = np.array([fin], float) if field in SCALARS and fin is not None else (
            np.array(fin, float) if fin is not None else (np.zeros(1) if field in SCALARS else np.zeros(3)))
        pts = tracks.setdefault(field, [(0.06, np.zeros(1) if field in SCALARS else np.zeros(3), False)])
        if pts[-1][0] < length - 1e-6:
            pts.append((length, fin, True))
    return tracks, length


def sample_track(pts, start, t):
    n = len(pts)
    if t >= pts[-1][0]:
        return pts[-1][1]
    prevT, prevV, i = 0.0, start, 0
    while pts[i][0] <= t:
        prevT, prevV = pts[i][0], pts[i][1]
        i += 1
    nextT, nextV = pts[i][0], pts[i][1]

    def slope(k):  # k = index into pts, -1 = the start point
        if k < 0 or k >= n - 1 or pts[k][2]:
            return prevV * 0
        aT, aV = (0.0, start) if k == 0 else (pts[k - 1][0], pts[k - 1][1])
        b = pts[k + 1]
        return (b[1] - aV) / max(1e-3, b[0] - aT)

    h = max(1e-3, nextT - prevT)
    u = min(1, max(0, (t - prevT) / h))
    m0, m1 = slope(i - 1) * h, slope(i) * h
    u2, u3 = u * u, u ** 3
    return prevV * (2 * u3 - 3 * u2 + 1) + m0 * (u3 - 2 * u2 + u) + nextV * (-2 * u3 + 3 * u2) + m1 * (u3 - u2)


def pose_at(hero, names, t):
    """the summed pose at time t of the combo `names` (each clip starts where the last ended)"""
    pose = {f: np.zeros(1) if f in SCALARS else np.zeros(3) for f in JOINTS + SCALARS}
    start = 0.0
    for idx, name in enumerate(names):
        tracks, length = build(hero_clips.CLIPS[name], hero)
        if t < start + length or idx == len(names) - 1:
            lt = t - start
            # (the stance layer springs out as a clip starts: HeroAnim's 4 Hz, damping 0.8 spring)
            stance_w = 0.0 if idx == 0 else spring_out(lt)
            for f, pts in tracks.items():
                v = sample_track(pts, pose[f], max(0.0, lt))
                st = STANCE[hero].get(f)
                if st is not None and stance_w:
                    v = v + np.array([st], float).ravel() * stance_w
                pose[f] = v
            break
        start += length
    for f, v in HOLD.get(hero, {}).items():
        pose[f] = pose[f] + np.array(v, float)
    return pose


def spring_out(t, hz=4, damping=0.8):
    x, v, w, h = 1.0, 0.0, 2 * math.pi * hz, 1 / 240
    for _ in range(int(t / h)):
        v += ((0 - x) * w * w - v * 2 * damping * w) * h
        x += v * h
    return x


# --- forward kinematics ------------------------------------------------------------------------------------------------
def solve(joints, pose):
    """every part's CFrame relative to the root part"""
    world = {"HumanoidRootPart": np.eye(4)}
    drop, push, shift = float(pose["Drop"][0]), float(pose["Push"][0]), float(pose["Shift"][0])
    T = {}
    for jn, key in NAMES.items():
        T[jn] = rot_yxz(pose[key])
    T["Root"] = trans(-shift, -drop, -push) @ rot_yxz(pose["Root"])
    pending = list(joints.values())
    while pending:
        rest = []
        for j in pending:
            if j["p0"] in world:
                m = T.get(j["name"], np.eye(4))
                world[j["p1"]] = world[j["p0"]] @ cf(j["c0"]) @ m @ np.linalg.inv(cf(j["c1"]))
            else:
                rest.append(j)
        if len(rest) == len(pending):
            break
        pending = rest
    return world


def legs(joints, world, rest):
    """the legs bend so the feet stay where they stood (plain two-bone bend, knee forward)"""
    for side in ("Left", "Right"):
        hipJ, kneeJ, ankJ = joints[side + "Hip"], joints[side + "Knee"], joints[side + "Ankle"]
        hip = (world["LowerTorso"] @ cf(hipJ["c0"]))[:3, 3]
        foot = rest[side + "Foot"]
        ank = (foot @ cf(ankJ["c1"]))[:3, 3]
        l1 = np.linalg.norm(-cf(hipJ["c1"])[:3, 3] + cf(kneeJ["c0"])[:3, 3])
        l2 = np.linalg.norm(-cf(kneeJ["c1"])[:3, 3] + cf(ankJ["c0"])[:3, 3])
        d = ank - hip
        dist = min(np.linalg.norm(d), l1 + l2 - 1e-4)
        dn = d / max(1e-6, np.linalg.norm(d))
        a = math.acos(max(-1, min(1, (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist))))
        fwd = np.array([0, 0, -1.0])
        side_ax = np.cross(dn, fwd)
        side_ax /= max(1e-6, np.linalg.norm(side_ax))
        # thigh: from the hip-ankle line, turned forward by a
        thigh = dn * math.cos(a) + np.cross(side_ax, dn) * math.sin(a)
        knee = hip + thigh * l1
        shin = (ank - knee) / max(1e-6, np.linalg.norm(ank - knee))
        for part, p0, dv, ln in ((side + "UpperLeg", hip, thigh, l1), (side + "LowerLeg", knee, shin, l2)):
            y = -dv
            x = np.array([1.0, 0, 0]) - y * y[0]
            x /= np.linalg.norm(x)
            z = np.cross(x, y)
            m = np.eye(4)
            m[:3, 0], m[:3, 1], m[:3, 2] = x, y, z
            m[:3, 3] = p0 + dv * ln / 2
            world[part] = m
        world[side + "Foot"] = foot


# --- drawing -------------------------------------------------------------------------------------------------------------
FACES = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]


def boxes(world, parts):
    out = []
    for name, entries in parts.items():
        if name not in world or name == "HumanoidRootPart":
            continue
        e = entries[0]
        out.append((world[name], e["size"], e["color"]))
    return out


def weapon_boxes(world, parts):
    out = []
    hands = {h: cf(parts[h][0]["cf"]) for h in ("RightHand", "LeftHand")}
    for e in parts.get("HeroWeapon", []):
        rel = cf(e["cf"])
        # the weapon hangs from whichever hand it was nearest in the dumped pose
        best = min(hands, key=lambda h: np.linalg.norm(rel[:3, 3] - hands[h][:3, 3]))
        hand_rel = np.linalg.inv(hands[best]) @ rel
        out.append((world[best] @ hand_rel, e["size"], e["color"]))
    return out


def render(items, size=(300, 330), yaw=135, scale=48):
    img = Image.new("RGB", size, (200, 206, 214))
    dr = ImageDraw.Draw(img)
    cy, sy = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    # camera at the front right, looking back at the hero (the hero faces -Z)
    view = np.array([[cy, 0, -sy], [0, 1, 0], [sy, 0, cy]])
    light = np.array([0.4, 0.8, 0.45])
    light /= np.linalg.norm(light)
    polys = []
    for m, s, col in items:
        hx, hy, hz = (v / 2 for v in s)
        corners = np.array([[x, y, z, 1] for x in (-hx, hx) for y in (-hy, hy) for z in (-hz, hz)])
        w = (m @ corners.T).T[:, :3]
        for f in FACES:
            p = w[list(f)]
            n = np.cross(p[1] - p[0], p[2] - p[0])
            if np.linalg.norm(n) < 1e-9:
                continue
            n /= np.linalg.norm(n)
            c = (view @ p.T).T
            nv = view @ n
            if nv[2] <= 0:  # facing away from the camera (the camera looks along -z in view space)
                continue
            shade = 0.55 + 0.45 * max(0, float(n @ light))
            depth = c[:, 2].mean()
            pts = [(size[0] / 2 + q[0] * scale, size[1] * 0.42 - q[1] * scale) for q in c]
            polys.append((depth, pts, tuple(int(255 * min(1, ch * shade)) for ch in col)))
    for _, pts, col in sorted(polys, key=lambda p: p[0]):
        dr.polygon(pts, fill=col, outline=(40, 40, 40))
    return img


def frames(hero, names, times):
    joints, parts = load_rig(hero)
    zero = {f: np.zeros(1) if f in SCALARS else np.zeros(3) for f in JOINTS + SCALARS}
    rest = solve(joints, zero)
    # the feet: a step out into the wide stance, as HeroMoves.PlantStep (left 0.5 forward, -0.1 right)
    rest["LeftFoot"] = trans(-0.1, 0, -0.5) @ rest["LeftFoot"]
    rest["RightFoot"] = trans(0.05, 0, 0.1) @ rest["RightFoot"]
    out = []
    for t in times:
        p = pose_at(hero, names, t)
        w = solve(joints, p)
        legs(joints, w, rest)
        out.append(render(boxes(w, parts) + weapon_boxes(w, parts)))
    return out


def main():
    hero, names, path = sys.argv[1], sys.argv[2].split(","), sys.argv[3]
    font = ImageFont.truetype("arialbd.ttf", 18)
    rows = []
    for name in names:
        ims = frames(hero, [name], STRIP)
        row = Image.new("RGB", (300 * len(ims), 360), (18, 18, 22))
        for i, (t, im) in enumerate(zip(STRIP, ims)):
            row.paste(im, (300 * i, 30))
            ImageDraw.Draw(row).text((300 * i + 6, 6), "%s %.2f s" % (name, t), fill=(255, 220, 120), font=font)
        rows.append(row)
    sheet = Image.new("RGB", (rows[0].width, 360 * len(rows)))
    for i, r in enumerate(rows):
        sheet.paste(r, (0, 360 * i))
    sheet.save(path)
    print("preview", path)


if __name__ == "__main__":
    main()
