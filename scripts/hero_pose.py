"""Hero pose capture: plays the Swordmaster's sword combo in Studio (test/heropose) with the animation clock stepped
by hand, photographs every 1/30 s from the game camera and from the side at iPhone 13 landscape size, and writes
the measured numbers (foot slide, contact time, the sword tip's path).

  python scripts/hero_pose.py <out folder>            capture into <out>/frames/*.png, <out>/boxes.json, <out>/numbers.txt
  python scripts/hero_pose.py <out folder> --sheets   only remake the strips and clips from the frames

Output besides the frames: <out>/strip_<view>_<move>.png (8 frames per move, cropped round the hero),
<out>/combo_<view>.mp4 (real time) and <out>/combo_<view>_slow.mp4 (quarter speed).
Takes the shared Studio lock (tools/studio.lock of the main checkout) and closes only the Studio it opened.
"""
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
MAIN = r"C:\Projekte\dungeon-defender"
LOCK = os.path.join(MAIN, "tools", "studio.lock")
ROJO = os.path.join(MAIN, "tools", "rojo.exe")
FFMPEG = (glob.glob(os.path.join(MAIN, "tools", "ffmpeg", "*", "bin", "ffmpeg.exe"))
          + glob.glob(os.path.join(MAIN, "tools", "ffmpeg", "bin", "ffmpeg.exe")) + [shutil.which("ffmpeg") or "ffmpeg"])[0]
# per hero (--hero <id>): the moves filmed and the frame (30 fps) each is pressed on
SCHEDULES = {
    "Swordmaster": "slashRight:0,slashLeft:16,chop:32",
    "RuneMage": "cast:0,castLeft:16,raise:40,slam:76",
    "BeastHunter": "shoot:0,cast:24,raise:52",
}
HERO = sys.argv[sys.argv.index("--hero") + 1] if "--hero" in sys.argv else "Swordmaster"
MOVES = [x.split(":")[0] for x in SCHEDULES[HERO].split(",")]
# contact limits (6A: 0.07 s; the finisher chop may land at 0.10 s, HeroMoves ContactBy, Lemp 2026-12-13)
LIMIT = {"chop": 0.10}
# the moves whose contact is checked (a sword or a wrench hit; spells and arrows are checked by their own rules)
MELEE = {"slashRight", "slashLeft", "chop", "wrench", "wrenchBack"}
# the strip's frames: seconds after each press (wind-up, contact, hit-stop, follow-through, recovery, settle)
STRIP_T = [0.0, 0.033, 0.067, 0.1, 0.167, 0.267, 0.4, 0.5]


def take_lock():
    while os.path.exists(LOCK) and time.time() - os.path.getmtime(LOCK) < 25 * 60:
        print("waiting for the Studio lock:", open(LOCK).read().strip(), flush=True)
        time.sleep(60)
    with open(LOCK, "w") as f:
        f.write("hero pose capture %s" % time.strftime("%Y-%m-%dT%H:%M:%S"))


def capture(out):
    frames = os.path.join(out, "frames")
    os.makedirs(frames, exist_ok=True)
    place = os.path.join(ROOT, "tools", "htd-heropose.rbxl")
    os.makedirs(os.path.dirname(place), exist_ok=True)
    if "--no-build" not in sys.argv:   # (--no-build: film a place built earlier, e.g. from an older HeroAnim)
        proj = os.path.join(ROOT, "test", "heropose.project.json")
        tree = json.load(open(proj))
        tree["tree"]["ReplicatedStorage"]["HeroPoseTest"]["$attributes"].update({"Hero": HERO, "Moves": SCHEDULES[HERO]})
        if "--rig" in sys.argv:   # (only the rig as numbers: RIG lines, scripts/hero_rig.py)
            tree["tree"]["ReplicatedStorage"]["HeroPoseTest"]["$attributes"]["RigOnly"] = True
        tmp = os.path.join(ROOT, "test", "heropose.%s.project.json" % HERO)
        json.dump(tree, open(tmp, "w"), indent=1)
        try:
            subprocess.run([ROJO, "build", tmp, "-o", place], check=True)
        finally:
            os.remove(tmp)
    if "--build-only" in sys.argv:
        raise SystemExit(0)
    plugins = os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Plugins")
    shutil.copy(os.path.join(ROOT, "test", "heropose", "HTD_HeroPose.plugin.lua"), os.path.join(plugins, "HTD_HeroPose.lua"))
    studio = sorted(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Versions\*\RobloxStudioBeta.exe")), key=os.path.getmtime)[-1]
    take_lock()
    # keep the display on while filming (a dark screen gives black grabs)
    import ctypes
    ctypes.windll.kernel32.SetThreadExecutionState(0x80000000 | 0x00000002 | 0x00000001)
    logs = os.path.expandvars(r"%LOCALAPPDATA%\Roblox\logs\*Studio*.log")
    before = set(glob.glob(logs))
    proc = subprocess.Popen([studio, place])
    boxes, numbers, lag = {}, [], []
    try:
        log = None
        for _ in range(90):
            time.sleep(1)
            new = [p for p in glob.glob(logs) if p not in before]
            if new:
                log = max(new, key=os.path.getmtime)
                break
        if not log:
            raise SystemExit("no Studio log")
        title = "%s - Roblox Studio" % place
        rect = None
        seen, deadline, done = 0, time.time() + 1500, False
        while time.time() < deadline and not done:
            time.sleep(0.05)
            text = open(log, encoding="utf-8", errors="ignore").read()
            lines = [ln for ln in text.splitlines() if "[HEROPOSE]" in ln or "Script '" in ln or "Error" in ln and "Script" in ln]
            for ln in lines[seen:]:
                ln = re.sub(r"^[^\[]*\[FLog::\w+\] ", "", ln)
                m = re.search(r"\[HEROPOSE\] SHOT (\S+) ([\d.\- ]+)$", ln)
                if m:
                    t0 = time.time()
                    im = grab(title)
                    for _ in range(4):
                        # a black or tiny grab: the window lost the screen or was minimised (2026-12-13, half of a
                        # capture came out black); judge the game view itself, bring the window back, grab again
                        ok = im is not None and rect and im.width >= rect[2] and im.height >= rect[3] \
                            and im.crop(rect).convert("L").getextrema()[1] > 10
                        if ok:
                            break
                        print("  bad grab for", m.group(1), "- bringing Studio back", flush=True)
                        _active.clear()
                        im = grab(title)
                    if im is not None and rect:
                        im.crop(rect).save(os.path.join(frames, m.group(1) + ".png"))
                    lag.append(time.time() - t0)
                    boxes[m.group(1)] = [float(x) for x in m.group(2).split()]
                    with open(LOCK, "w") as f:
                        f.write("hero pose capture %s" % time.strftime("%Y-%m-%dT%H:%M:%S"))
                    continue
                print(ln[:240], flush=True)
                if "[HEROPOSE] CALIB" in ln:
                    rect = calibrate(grab(title))
                    print("game view in the window:", rect, flush=True)
                if "MEASURE" in ln or "TIP" in ln or "FEET" in ln or "GEAR" in ln or "[HEROPOSE] RIG" in ln:
                    numbers.append(ln.split("[HEROPOSE] ", 1)[1])
                if "[HEROPOSE] HERO" in ln and " true " not in ln:
                    raise SystemExit("the hero was not picked: " + ln)   # (all captures showed the Swordmaster, 2026-12-13)
                if "[HEROPOSE] DONE" in ln:
                    done = True
            seen = len(lines)
    finally:
        proc.kill()
        os.remove(LOCK) if os.path.exists(LOCK) and "hero pose" in open(LOCK).read() else None
    json.dump(boxes, open(os.path.join(out, "boxes.json"), "w"), indent=0)
    with open(os.path.join(out, "numbers.txt"), "w") as f:
        f.write("\n".join(numbers) + "\n")
    print("shots", len(boxes), "connector time per shot: max %.2f s, mean %.2f s" % (max(lag or [0]), sum(lag or [0]) / max(1, len(lag))))


def grab(title):
    """the Studio window as a picture (the connector's screenshots no longer work, 2026-12-12)"""
    from PIL import Image
    tmp = os.path.join(ROOT, "tools", "_heropose_grab.png")
    activate(title)
    r = subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-f", "gdigrab", "-draw_mouse", "0", "-i", "title=" + title, "-frames:v", "1", tmp])
    if r.returncode != 0 or not os.path.exists(tmp):
        return None
    im = Image.open(tmp).convert("RGB")
    im.load()
    return im


_active = {}


def activate(title):
    """bring the Studio window to the front once (gdigrab records the screen area: a window over it would show)"""
    if _active.get(title):
        return
    # maximised: the emulated phone screen is drawn as large as the window allows (605x279 in a normal window)
    ps = ("Add-Type -Name W -Namespace U -MemberDefinition '[DllImport(\"user32.dll\")] public static extern bool "
          "ShowWindow(System.IntPtr h, int c); [DllImport(\"user32.dll\")] public static extern bool SetForegroundWindow(System.IntPtr h);'; "
          "$p = Get-Process RobloxStudioBeta | Where-Object { $_.MainWindowTitle -eq '%s' } | Select-Object -First 1; "
          "if ($p) { [U.W]::ShowWindow($p.MainWindowHandle, 3) | Out-Null; [U.W]::SetForegroundWindow($p.MainWindowHandle) | Out-Null }"
          % title.replace("'", "''"))
    subprocess.run(["powershell", "-NoProfile", "-Command", ps])
    time.sleep(2)
    _active[title] = True


def calibrate(im):
    """the magenta rectangle the test shows = the game view"""
    import numpy as np
    a = np.asarray(im).astype(int)
    m = (a[:, :, 0] > 235) & (a[:, :, 1] < 30) & (a[:, :, 2] > 235)
    ys, xs = np.nonzero(m)
    if len(xs) < 1000:
        raise SystemExit("calibration: no magenta game view found in the Studio window")
    return (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)


def frames_of(out, view):
    """[(index, move, local t, path)] in order"""
    got = []
    for p in glob.glob(os.path.join(out, "frames", view + "_f*.png")):
        m = re.match(r".*_f(\d+)_(\w+?)_([\d.]+)\.png$", p)
        got.append((int(m.group(1)), m.group(2), float(m.group(3)), p))
    return sorted(got)


def crop_box(out, view, names, pad=0.25, aspect=0.8):
    """one crop for all these frames (so the hero does not jump): the union of the hero's boxes, padded"""
    boxes = json.load(open(os.path.join(out, "boxes.json")))
    got = [boxes[n] for n in names if n in boxes]
    # (a robust union: the 10th and 90th percentile of each edge, clamped to the view; a part far off screen in
    # one frame made the crop the whole frame)
    def pct(vals, q):
        vals = sorted(vals)
        return vals[min(len(vals) - 1, int(q * len(vals)))]
    x0 = max(0, pct([g[0] for g in got], 0.1))
    y0 = max(0, pct([g[1] for g in got], 0.1))
    x1 = min(1, pct([g[2] for g in got], 0.9))
    y1 = min(1, pct([g[3] for g in got], 0.9))
    return x0, y0, x1, y1


def sheets(out):
    from PIL import Image, ImageDraw, ImageFont
    font = ImageFont.truetype("arialbd.ttf", 18)
    for view in ("game", "front"):
        fr = frames_of(out, view)
        if not fr:
            continue
        W, H = Image.open(fr[0][3]).size
        names = [os.path.basename(p)[:-4] for *_, p in fr]
        x0, y0, x1, y1 = crop_box(out, view, names)
        # (the union of the hero's boxes over the whole combo, padded: the same crop in every frame, so he does not jump)
        padx, pady = (x1 - x0) * 0.08, (y1 - y0) * 0.08
        box = (max(0, int((x0 - padx) * W)), max(0, int((y0 - pady) * H)), min(W, int((x1 + padx) * W)), min(H, int((y1 + pady) * H)))
        ch = 300
        cw = int(ch * (box[2] - box[0]) / max(1, box[3] - box[1]))
        for move in MOVES:
            mine = [f for f in fr if f[1] == move]
            picks = []
            longest = max(f[2] for f in mine)
            for t in STRIP_T + [x for x in (0.6, 0.7, 0.8) if x <= longest + 0.01]:
                best = min(mine, key=lambda f: abs(f[2] - t))
                if abs(best[2] - t) < 0.02 and best not in picks:
                    picks.append(best)
            strip = Image.new("RGB", (cw * len(picks), ch + 30), (24, 24, 28))
            d = ImageDraw.Draw(strip)
            for i, f in enumerate(picks):
                im = Image.open(f[3]).convert("RGB").crop(box).resize((cw, ch), Image.LANCZOS)
                strip.paste(im, (i * cw, 30))
                d.text((i * cw + 8, 6), "%.2f s" % f[2], fill=(240, 230, 200), font=font)
            strip.save(os.path.join(out, "strip_%s_%s.png" % (view, move)))
        # clips: the whole frame (phone size) at 30 fps and at quarter speed
        tmp = os.path.join(out, "_seq")
        shutil.rmtree(tmp, ignore_errors=True)
        os.makedirs(tmp)
        for i, f in enumerate(fr):
            shutil.copy(f[3], os.path.join(tmp, "%04d.png" % i))
        for name, rate in (("combo_%s.mp4" % view, 30), ("combo_%s_slow.mp4" % view, 7.5)):
            subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-framerate", str(rate), "-i", os.path.join(tmp, "%04d.png"),
                            "-vf", "scale=trunc(iw/2)*2:trunc(ih/2)*2", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-r", "30",
                            os.path.join(out, name)], check=True)
        shutil.rmtree(tmp, ignore_errors=True)
    print("sheets in", out)


def analyze(out):
    """the measured checks (6A): feet slide under 0.02 studs, the blade at the target within 0.07 s of the press."""
    lines = open(os.path.join(out, "numbers.txt")).read().splitlines()
    tips = {}
    for ln in lines:
        p = ln.split()
        if p and p[0] == "TIP":
            tips.setdefault(int(p[2]), []).append((float(p[1]), float(p[3]), float(p[4]), float(p[5])))
    gears = {}
    for ln in lines:
        p = ln.split()
        if p and p[0] == "GEAR":
            gears.setdefault(int(p[2]), []).append((float(p[1]), float(p[3]), float(p[4]), float(p[5]),
                                                     None if p[6] == "-" else float(p[6])))
    res = []
    for ln in lines:
        p = ln.split()
        if p and p[0] == "MEASURE":
            move, slide = p[1], float(p[3])
            m = MOVES.index(move) + 1
            tr = tips.get(m, [])
            contact = None
            if tr:
                # (the blade reaches the target: the first moment the tip is within 0.15 studs of its farthest point in
                # front of the hero in the move's first 0.15 s, the hit-stop window; the shudder on impact keeps a speed-based test from working)
                t0 = tr[0][0]
                early = [r for r in tr if r[0] - t0 <= LIMIT.get(move, 0.07) + 0.08]
                far = max(r[1] for r in early)
                contact = next(r[0] - t0 for r in early if r[1] >= far - 0.15)
            if move not in MELEE:
                res.append("%s: foot slide %.3f studs (%s, limit 0.02)" % (move, slide, "PASS" if slide < 0.02 else "FAIL"))
                gear = [g for g in gears.get(m, [])]
                if move == "shoot" and gear:
                    # the string hand holds the string while drawn (under 0.25 studs from it); where the bow is when
                    # the arrow leaves (0.07 s) = Config Shot.Origin (forward, up, right of the root)
                    t0 = gear[0][0]
                    drawn = [g[4] for g in gear if g[4] is not None]
                    worst = max(drawn) if drawn else None
                    res.append("shoot: string hand off the string at full draw by %s (%s, limit 0.25)" % (
                        "%.3f" % worst if worst is not None else "never drawn",
                        "PASS" if worst is not None and worst < 0.25 else "FAIL"))
                    rel = min(gear, key=lambda g: abs(g[0] - t0 - 0.07))
                    res.append("shoot: bow grip at release forward %.2f up %.2f right %.2f" % rel[1:4])
                if HERO == "RuneMage" and move in ("cast", "castLeft") and tr:
                    t0 = tr[0][0]
                    rel = min(tr, key=lambda r: abs(r[0] - t0 - 0.07))
                    res.append("%s: staff tip at 0.07 s forward %.2f up %.2f right %.2f" % ((move,) + rel[1:4]))
                continue
            res.append("%s: foot slide %.3f studs (%s, limit 0.02), contact %s (%s, limit %.2f s)" % (
                move, slide, "PASS" if slide < 0.02 else "FAIL",
                "%.3f s" % contact if contact is not None else "not found",
                "PASS" if contact is not None and contact <= LIMIT.get(move, 0.07) + 0.005 else "FAIL", LIMIT.get(move, 0.07)))
    with open(os.path.join(out, "checks.txt"), "w") as f:
        f.write("\n".join(res) + "\n")
    print("\n".join(res))


if __name__ == "__main__":
    out = os.path.abspath(sys.argv[1])
    os.makedirs(out, exist_ok=True)
    if "--sheets" not in sys.argv:
        capture(out)
    if "--rig" in sys.argv:
        raise SystemExit(0)
    sheets(out)
    analyze(out)
