"""Device pass: plays the Rule 1 route (Outpost, Shop, Pets, Backpack, a run with a Ranger, its upgrade panel) once per
device in Studio's Device Emulator, measures every screen (test/devices/Devices.client.luau), takes a screenshot at
each step and makes one labelled sheet per device plus an overview.

  python scripts/device_pass.py                  every device below
  python scripts/device_pass.py ipad_old xbox_4k only these
  python scripts/device_pass.py --list           the emulator's device ids found in Studio's files (to fix SIM ids)
  python scripts/device_pass.py --plaza          the same devices in the Trading Plaza place (<key>_plaza)
  python scripts/device_pass.py --maps45         v90's new parts: Summon, an egg hatch, the map table, a run on Map 4
                                                 and on Map 5 (<key>_maps45)
  python scripts/device_pass.py --loadout        the loadout batch: My defenders (the picker), a run's build bar with
                                                 five cards, a Ranger's panel, its two branches, a Mana Well (<key>_loadout;
                                                 the stand-in defenders are on in this place)
  python scripts/device_pass.py --sheets         only remake the sheets from reviews/devices/results.json

Output: reviews/devices/<key>/<step>.png, reviews/devices/<key>-sheet.jpg, reviews/devices/overview.jpg,
reviews/devices/results.json. Ratings (1-10, written after looking at the sheets) go in reviews/devices/ratings.json
as {"<key>": [score, "one line why"]} and are printed on the sheets.
Takes tools/studio.lock like the other Studio scripts and closes each Studio it opened.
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
OUT = os.path.join(ROOT, "reviews", "devices")
TOOLS = os.path.join(ROOT, "tools")
# the one shared Studio lock on this PC (worktrees too: per-folder locks let two runs kill each other, 2026-11-29)
LOCK = os.environ.get("HTD_STUDIO_LOCK", r"C:\Projekte\dungeon-defender\tools\studio.lock")
if not os.path.isdir(os.path.dirname(LOCK)):
    LOCK = os.path.join(TOOLS, "studio.lock")
# the route (test/devices/Devices.server.luau): every side-menu screen and its tabs, the trade screens, a run
STEPS = ["Outpost", "Summon", "Units", "SummonTen", "Menu",
         "Dock-Shop", "Tab-Shop-Titles", "Tab-Shop-Skins", "Tab-Shop-Robux", "Tab-Shop-Codes",
         "Dock-Daily", "Dock-Backpack", "Dock-Heroes", "Dock-Quests", "Dock-Pets", "Dock-Season",
         "Dock-Looks", "Tab-Looks-Codex", "Dock-Trade", "Dock-Book", "Tab-Book-Defenders", "Tab-Book-Legends",
         "Maps", "TradeRequest", "TradeWindow", "TradeConfirm",
         "Run", "Defender", "Barricade", "Boss", "Victory"]
# --plaza: the same devices in the Trading Plaza place (its look and its screens; key <device>_plaza)
# UNIT_LOOKS=1: after the Barricade, every Legendary/Mythic unit's own look at each level (3 groups x 3 levels) and the
# Rare/Epic banners (test/devices/Devices.server.luau, Lemp 2026-12-16)
if os.environ.get("UNIT_LOOKS") == "1":
    i = STEPS.index("Barricade") + 1
    STEPS[i:i] = ["UnitLooks%d-L%d" % (g, l) for g in (1, 2, 3) for l in (1, 2, 3)] + ["UnitBanners"]
PLAZA_STEPS = ["Outpost", "Summon", "Units", "SummonTen", "Menu", "Trade", "Stall", "Dock-Shop", "Dock-Pets", "Dock-Backpack", "Dock-Book"]
# --maps45: v90's new screens and maps (Summon, Pets with an egg hatch, Maps, Stormspire Cliffs and Sunken Crypt)
MAPS45_STEPS = ["Outpost", "Summon", "Units", "SummonTen", "Dock-Pets", "Hatch", "Maps",
                "Map4_Run", "Map4_Defender", "Map4_Boss", "Map4_Victory",
                "Map5_Run", "Map5_Defender", "Map5_Boss", "Map5_Victory"]
# --loadout: the loadout picker, the build bar of five, a level 3 branch choice and a new defender's panel
LOADOUT_STEPS = ["Outpost", "Units", "Run", "Defender", "Branch_Defender", "Well_Defender",
                 # (each defender with its panel, at level 1, level 2 and at level 3 with its first branch)
                 ] + ["%s%d_Defender" % (name, level) for name in ("Well", "Drum", "Catapult", "Bloom", "Sower", "Prism", "Gale", "Hive", "Guard",
                                                                           "Ranger", "Flame", "Frost", "Storm", "Ballista") for level in (1, 2, 3)]
MODE_STEPS = {"maps45": MAPS45_STEPS, "loadout": LOADOUT_STEPS}
SUFFIX = {"plaza": " - Trading Plaza", "maps45": " - Maps 4 and 5, summon and eggs", "loadout": " - loadout and new defenders"}
CHECKS = ["Cut", "TV safe", "Thumbs", "Tap", "Text", "Fits", "Overlap", "Road"]

# key, label on the sheet, Studio emulator id (SIM), input, the screen it reports (landscape, UI pixels, measured 2026-11-25)
# SIM ids are the ones Studio's StudioDeviceSimulatorService:GetDeviceListAsync() lists (Studio 0.748, 2026-11-25).
# Studio has no 4K preset and no custom device through the API: the PS5 preset also reports 1920x1080 UI pixels, so
# xbox_4k checks the second console preset; the 4K UI scale (Ui.fitRoot grows to 3x) is checked by test/gamepad.
DEVICES = [
    ("iphone_se", "iPhone 7 / SE 2nd gen - oldest small iPhone preset", "iphone_7", "touch", (666, 374)),
    ("iphone_new", "iPhone 16 Pro Max - newest big iPhone (notch side)", "iphone_16_pro_max", "touch", (830, 439)),
    ("android_old", "Galaxy A06 - cheap small Android (smallest Android preset)", "samsung_galaxy_a06", "touch", (705, 338)),
    ("android_new", "Galaxy S25 Ultra - new big Android", "samsung_galaxy_s25_ultra", "touch", (685, 338)),
    ("ipad_old", "iPad 6th gen (2018) - old iPad", "ipad_6th_generation", "touch", (1023, 768)),
    ("ipad_pro", "iPad Pro 13 (M5) - newest iPad", "ipad_pro_M5_13in", "touch", (1375, 1032)),
    ("xbox_1080", "Xbox, 1080p TV, controller", "xbox", "pad", (1919, 1079)),
    ("xbox_4k", "PS5 preset, TV, controller (Studio has no 4K preset)", "ps5", "pad", (1919, 1079)),
    ("tv_touch", "Touch screen TV, 1080p", "hd_1080", "touch", (1919, 1079)),
    ("pc_laptop", "PC laptop (Studio's average Windows preset), mouse", "average_windows", "mouse", (1365, 768)),
    # (full check 2026-12-21: Studio draws a 1080p TV 1:1 and the 1920x1080 screen shows only its top-left corner, so
    # the pictures of the console and the touch TV come from the 720p preset, same 16:9 layout, the whole view in frame)
    ("xbox_720", "Console layout on a 720p view (controller), whole TV picture", "hd_720", "pad", (1279, 719)),
    ("tvtouch_720", "Touch TV layout on a 720p view, whole picture", "hd_720", "touch", (1279, 719)),
]


def take_lock():
    while os.path.exists(LOCK) and time.time() - os.path.getmtime(LOCK) < 25 * 60:
        print("waiting for the Studio lock:", open(LOCK).read().strip(), flush=True)
        time.sleep(60)
    with open(LOCK, "w") as f:
        f.write("device pass %s" % time.strftime("%Y-%m-%dT%H:%M:%S"))


def project(key, sim, inputs, plaza=False):
    """writes tools/htd-devices-<key>.project.json and builds the place"""
    marker = {"$className": "RemoteEvent",
              "$attributes": {"Device": key, "SimDevice": sim, "Input": inputs, "Hold": 4,
                              "HoldSteps": os.environ.get("HOLD_STEPS", ""),
                              "HoldLong": int(os.environ.get("HOLD_LONG", "100")),
                              "UnitLooks": os.environ.get("UNIT_LOOKS") == "1"}}
    shared = {"Shared": {"$path": "../src/shared"}, "DeviceTest": marker}
    if plaza == "maps45":
        shared["Maps45Pass"] = {"$className": "Folder"}   # test/devices: the v90 route
    elif plaza == "loadout":
        shared["LoadoutPass"] = {"$className": "Folder"}  # test/devices: the loadout route
        shared["$attributes"] = {"StandIns": True}        # Config.TowerShown: the defenders without art yet
    elif plaza:
        shared["PlazaPreview"] = {"$className": "Folder"}   # server/Plaza: this place is the Trading Plaza
    if inputs == "pad":
        shared["GamepadTest"] = {"$className": "Folder"}   # Gamepad.luau acts as if a controller is in use
    if inputs == "touch":
        shared["MobileTest"] = {"$className": "Folder"}    # Ui.isTouch even if the emulator profile is a desktop size
    tree = {
        "name": "htd-devices-" + key,
        "tree": {
            "$className": "DataModel",
            "ReplicatedStorage": shared,
            "ServerScriptService": {"Server": {"$path": "../src/server"},
                                    "DevicesServer": {"$path": "../test/devices/Devices.server.luau"}},
            "StarterPlayer": {"StarterPlayerScripts": {"Client": {"$path": "../src/client"},
                                                       "DevicesClient": {"$path": "../test/devices/Devices.client.luau"}}},
            "MaterialService": {"$path": "../src/materials"},
        },
    }
    path = os.path.join(TOOLS, "htd-devices-%s.project.json" % key)
    with open(path, "w") as f:
        json.dump(tree, f, indent=1)
    place = os.path.join(TOOLS, "htd-devices-%s.rbxl" % key)
    subprocess.run([os.path.join(TOOLS, "rojo.exe"), "build", path, "-o", place], check=True)
    return place


def studio_exe():
    found = sorted(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Versions\*\RobloxStudioBeta.exe")), key=os.path.getmtime)
    if not found:
        sys.exit("Roblox Studio not found")
    return found[-1]


def install_plugin():
    plugins = os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Plugins")
    os.makedirs(plugins, exist_ok=True)
    shutil.copy(os.path.join(ROOT, "test", "devices", "HTD_Devices.plugin.lua"), os.path.join(plugins, "HTD_Devices.lua"))


class Connector:
    """one connection to Studio's own connector per device run; finds that device's Studio by its file name"""
    def __init__(self, key):
        self.key, self.s, self.failed = key, None, None

    def studio(self):
        # one failed connect is final: each retry waits 20 s, so the shots fell behind the
        # route and every shot after the 8th showed Studio's edit view (device pass 2026-12-12)
        if self.failed:
            raise RuntimeError(self.failed)
        try:
            return self._studio()
        except BaseException as e:  # noqa: BLE001
            self.failed = str(e)[:120] or "connector failed"
            raise

    def _studio(self):
        from studio_mcp import Studio
        if self.s is None:
            self.s = Studio()
        if not self.s.studio_id:
            for _ in range(10):   # Studio connects to the connector a few seconds after it starts
                found = [x for x in self.s.studios() if x.get("name") == "htd-devices-%s.rbxl" % self.key]
                if found:
                    self.s.studio_id = found[0]["id"]
                    break
                time.sleep(2)
            else:
                raise RuntimeError("this device's Studio is not on the connector")
        return self.s

    def close(self):
        if self.s:
            self.s.close()


def window_grab(path, key):
    """the Studio window (title: the place's full path - Roblox Studio)"""
    ffmpeg = (glob.glob(os.path.join(TOOLS, "ffmpeg", "*", "bin", "ffmpeg.exe")) + glob.glob(os.path.join(TOOLS, "ffmpeg", "bin", "ffmpeg.exe"))
              + [shutil.which("ffmpeg") or "ffmpeg"])[0]
    title = "%s - Roblox Studio" % os.path.join(TOOLS, "htd-devices-%s.rbxl" % key)
    subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-f", "gdigrab", "-i", "title=" + title, "-frames:v", "1", path])


def print_window(path, key):
    """the Studio window through PrintWindow(PW_RENDERFULLCONTENT): unlike gdigrab it sees the GPU-drawn game view
    (2026-12-10: with Studio's MCP server off, gdigrab gave an empty sky)"""
    import ctypes
    from ctypes import wintypes
    from PIL import Image
    u, g = ctypes.windll.user32, ctypes.windll.gdi32
    u.SetProcessDPIAware()
    title = "%s - Roblox Studio" % os.path.join(TOOLS, "htd-devices-%s.rbxl" % key)
    hwnd = u.FindWindowW(None, title)
    if not hwnd:
        found = []

        @ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
        def each(h, _):
            n = u.GetWindowTextLengthW(h)
            buf = ctypes.create_unicode_buffer(n + 1)
            u.GetWindowTextW(h, buf, n + 1)
            if ("htd-devices-%s" % key) in buf.value and "Roblox Studio" in buf.value and u.IsWindowVisible(h):
                found.append(h)
            return True
        u.EnumWindows(each, 0)
        if not found:
            raise RuntimeError("no Studio window for " + key)
        hwnd = found[0]
    big = os.environ.get("HTD_BIGWINDOW")   # "2600x1500": a window bigger than the screen, so a 1080p emulator view fits
    if big and not getattr(print_window, "sized_" + key, False):
        bw, bh = (int(v) for v in big.split("x"))
        u.ShowWindow(hwnd, 1)
        u.SetWindowPos(hwnd, 0, 0, 0, bw, bh, 0x0004 | 0x0010)
        setattr(print_window, "sized_" + key, True)
        time.sleep(3)
    elif os.environ.get("HTD_MAXIMISE") == "1" and not u.IsZoomed(hwnd):
        # (full check 2026-12-21: the 1280x891 window drew a phone only 450 px wide; maximised the game view is
        # about 1.5x bigger, closer to the phone's own pixels)
        u.ShowWindow(hwnd, 3)
        time.sleep(2)
    r = wintypes.RECT()
    u.GetWindowRect(hwnd, ctypes.byref(r))
    w, h = r.right - r.left, r.bottom - r.top
    hdc = u.GetWindowDC(hwnd)
    mem = g.CreateCompatibleDC(hdc)
    bmp = g.CreateCompatibleBitmap(hdc, w, h)
    g.SelectObject(mem, bmp)
    ok = u.PrintWindow(hwnd, mem, 2)
    class BIH(ctypes.Structure):
        _fields_ = [("biSize", wintypes.DWORD), ("biWidth", ctypes.c_long), ("biHeight", ctypes.c_long),
                    ("biPlanes", wintypes.WORD), ("biBitCount", wintypes.WORD), ("biCompression", wintypes.DWORD),
                    ("biSizeImage", wintypes.DWORD), ("biXPelsPerMeter", ctypes.c_long), ("biYPelsPerMeter", ctypes.c_long),
                    ("biClrUsed", wintypes.DWORD), ("biClrImportant", wintypes.DWORD)]
    bih = BIH(ctypes.sizeof(BIH), w, -h, 1, 32, 0, 0, 0, 0, 0, 0)
    buf = ctypes.create_string_buffer(w * h * 4)
    g.GetDIBits(mem, bmp, 0, h, buf, ctypes.byref(bih), 0)
    g.DeleteObject(bmp)
    g.DeleteDC(mem)
    u.ReleaseDC(hwnd, hdc)
    if not ok:
        raise RuntimeError("PrintWindow failed")
    Image.frombuffer("RGB", (w, h), buf, "raw", "BGRX", 0, 1).save(path)


def capture(path, key, conn):
    """screenshot of the game view through Studio's connector; the whole Studio window as a fallback"""
    try:
        conn.studio().shot(path)
        return "connector"
    except BaseException as e:  # noqa: BLE001 (SystemExit from studio_mcp too)
        try:
            print_window(path, key)
            return "printwindow (%s)" % str(e)[:60]
        except Exception as e2:  # noqa: BLE001
            window_grab(path, key)
            return "window (%s; %s)" % (str(e)[:60], str(e2)[:60])


def run_device(key, label, sim, inputs, expect, plaza=False):
    place = project(key, sim, inputs, plaza)
    folder = os.path.join(OUT, key)
    os.makedirs(folder, exist_ok=True)
    # (every log that exists now: with another Studio open, the newest log can be that Studio's)
    before = set(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\logs\*Studio*.log")))
    proc = subprocess.Popen([studio_exe(), place])
    log = None
    for _ in range(90):
        time.sleep(1)
        new = [p for p in glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\logs\*Studio*.log")) if p not in before]
        if new:
            log = max(new, key=os.path.getmtime)
            break
    result = {"label": label, "sim": sim, "input": inputs, "expect": expect, "steps": {}, "lines": [],
              "plaza": plaza}
    if not log:
        proc.kill()
        result["error"] = "no Studio log"
        return result
    conn = Connector(key)
    try:
        try:   # connect now (Studio is still loading the place); a miss is final, so no shot waits for it
            conn.studio()
        except BaseException as e:  # noqa: BLE001
            print("connector not ready yet:", str(e)[:120], flush=True)
        seen = 0
        deadline = time.time() + 1700 + 150 * max(0, len(STEPS) - 31)   # (about 33 steps; UNIT_LOOKS adds 10)
        done = False
        while time.time() < deadline and not done:
            time.sleep(0.5)
            try:
                text = open(log, encoding="utf-8", errors="ignore").read()
            except OSError:
                continue
            # (FLog::CreatorError: every script error, also one that stops a script from compiling. A HUD script that
            # did not compile left a run with no HUD and "0 problems", fix pass 2026-12-22)
            # ("Failed to upload TexturePack": Studio's own asset upload being rate limited (HTTP 429), not the game)
            lines = [ln for ln in text.splitlines() if "[DEVICES]" in ln or "Script '" in ln
                     or ("FLog::CreatorError" in ln and "Failed to upload TexturePack" not in ln)]
            for ln in lines[seen:]:
                if "FLog::CreatorError" in ln:
                    result.setdefault("errors", []).append(re.sub(r"^[^\[]*\[FLog::\w+\] ", "", ln))
                    ln = "SCRIPT ERROR " + re.sub(r"^[^\[]*\[FLog::\w+\] ", "", ln)
                ln = re.sub(r"^[^\[]*\[FLog::\w+\] ", "", ln)
                result["lines"].append(ln)
                print(ln[:240], flush=True)
                m = re.search(r"\[DEVICES\] SHOT (\S+) (\S+)", ln)
                if m:
                    step = m.group(2)
                    how = capture(os.path.join(folder, step + ".png"), key, conn)
                    result["steps"].setdefault(step, {})["shot"] = how
                m = re.search(r"\[DEVICES\] CHECK (\S+) (\S+) (.+?) (\d+)(?:: (.*))?$", ln)
                if m:
                    result["steps"].setdefault(m.group(2), {}).setdefault("checks", {})[m.group(3)] = \
                        [int(m.group(4)), m.group(5) or ""]
                m = re.search(r"\[DEVICES\] SIZE \S+ (\S+) viewport (\d+)x(\d+) inset (\d+),(\d+)", ln)
                if m:
                    result["steps"].setdefault(m.group(1), {})["viewport"] = [int(m.group(2)), int(m.group(3))]
                    result["steps"][m.group(1)]["size_line"] = ln
                if "[DEVICES] DONE" in ln or "play test finished" in ln:
                    done = True
            seen = len(lines)
        time.sleep(2)
    finally:
        conn.close()
        proc.kill()

    print("== %s script errors: %d" % (key, len(result.get("errors", []))), flush=True)
    with open(LOCK, "w") as f:   # keep the lock fresh between devices
        f.write("device pass %s" % time.strftime("%Y-%m-%dT%H:%M:%S"))
    return result


def sheets(results, overview=True):
    from PIL import Image, ImageDraw, ImageFont
    try:
        font = ImageFont.truetype("arialbd.ttf", 22)
        small = ImageFont.truetype("arial.ttf", 16)
    except OSError:
        font = small = ImageFont.load_default()
    ratings = {}
    rpath = os.path.join(OUT, "ratings.json")
    if os.path.exists(rpath):
        ratings = json.load(open(rpath, encoding="utf-8"))
    cell_w, cell_h = 480, 270
    make_overview, overview = overview, []
    for key, r in results.items():
        steps = MODE_STEPS.get(r.get("plaza")) or (PLAZA_STEPS if r.get("plaza") else STEPS)
        cols = 4
        rows = (len(steps) + cols - 1) // cols
        text_h = 50 + 20 * (len(steps) + 2)
        sheet = Image.new("RGB", (cols * cell_w, 60 + rows * (cell_h + 30) + text_h), (18, 16, 14))
        d = ImageDraw.Draw(sheet)
        score = ratings.get(key)
        title = r["label"] + ("   -   rating %s/10: %s" % (score[0], score[1]) if score else "")
        d.text((14, 16), title, fill=(255, 225, 150), font=font)
        thumbs = []
        for i, step in enumerate(steps):
            x, y = (i % cols) * cell_w, 60 + (i // cols) * (cell_h + 30)
            info = r["steps"].get(step, {})
            vp = info.get("viewport")
            bad = sum(c[0] for c in info.get("checks", {}).values()) if info.get("checks") else None
            caption = "%d. %s%s%s" % (i + 1, step, ("  (%dx%d)" % tuple(vp)) if vp else "",
                                     "" if bad is None else ("  ok" if bad == 0 else "  %d problems" % bad))
            d.text((x + 10, y + 4), caption, fill=(235, 235, 235) if not bad else (255, 150, 120), font=small)
            shot = os.path.join(OUT, key, step + ".png")
            if os.path.exists(shot):
                im = Image.open(shot).convert("RGB")
                im.thumbnail((cell_w - 10, cell_h - 4))
                sheet.paste(im, (x + 5, y + 26))
                if step in ("Outpost", "Run"):
                    thumbs.append(im)
            else:
                d.text((x + 20, y + 120), "no screenshot", fill=(255, 120, 120), font=font)
        y = 60 + rows * (cell_h + 30) + 10
        d.text((14, y), "Step".ljust(22) + "".join(c[:8].ljust(10) for c in CHECKS), fill=(255, 225, 150), font=small)
        for j, step in enumerate(steps):
            row = []
            for check in CHECKS:
                c = r["steps"].get(step, {}).get("checks", {}).get(check)
                row.append(("-" if c is None else ("ok" if c[0] == 0 else str(c[0]))).ljust(10))
            d.text((14, y + 20 * (j + 1)), step[:20].ljust(22) + "".join(row), fill=(220, 220, 220), font=small)
        d.text((14, y + 20 * (len(steps) + 1)), "numbers = how many things broke the rule (test/devices/Devices.client.luau)",
               fill=(160, 160, 160), font=small)
        sheet.save(os.path.join(OUT, key + "-sheet.jpg"), quality=88)
        overview.append((key, r["label"], score, thumbs))
    if overview and make_overview:
        w, h = 480, 270
        ov = Image.new("RGB", (60 + 2 * w + 520, len(overview) * (h + 10) + 10), (18, 16, 14))
        d = ImageDraw.Draw(ov)
        for i, (key, label, score, thumbs) in enumerate(overview):
            y = 10 + i * (h + 10)
            for j, im in enumerate(thumbs[:2]):
                t = im.copy()
                t.thumbnail((w, h))
                ov.paste(t, (10 + j * (w + 10), y))
            d.text((30 + 2 * w, y + 10), label, fill=(255, 225, 150), font=small)
            d.text((30 + 2 * w, y + 40), ("%s/10" % score[0]) if score else "not rated", fill=(255, 255, 255), font=font)
            if score:
                d.text((30 + 2 * w, y + 76), score[1][:60], fill=(200, 200, 200), font=small)
        ov.save(os.path.join(OUT, "overview.jpg"), quality=88)
    print("sheets in", OUT)


def list_ids():
    base = os.path.dirname(studio_exe())
    pattern = re.compile(r'"(iphone[\w]*|ipad[\w]*|samsung[\w]*|galaxy[\w]*|pixel[\w]*|xbox[\w]*|playstation[\w]*|ps\d[\w]*|\d+p|4k)"', re.I)
    found = set()
    for path in glob.glob(os.path.join(base, "**", "*.json"), recursive=True):
        try:
            text = open(path, encoding="utf-8", errors="ignore").read()
        except OSError:
            continue
        hits = pattern.findall(text)
        if hits:
            found.update(hits)
            print(path, len(hits))
    print(sorted(found))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--list" in sys.argv:
        return list_ids()
    rpath = os.path.join(OUT, "results.json")
    results = json.load(open(rpath, encoding="utf-8")) if os.path.exists(rpath) else {}
    if "--sheets" not in sys.argv:
        os.makedirs(OUT, exist_ok=True)
        install_plugin()
        take_lock()
        try:
            plaza = ("maps45" if "--maps45" in sys.argv else "loadout" if "--loadout" in sys.argv
                     else "plaza" if "--plaza" in sys.argv else False)
            for key, label, sim, inputs, expect in DEVICES:
                if args and key not in args:
                    continue
                if plaza:
                    key, label = key + "_" + plaza, label + SUFFIX[plaza]
                print("==", key, label, flush=True)
                results[key] = run_device(key, label, sim, inputs, expect, plaza)
                with open(rpath, "w", encoding="utf-8") as f:
                    json.dump(results, f, indent=1)
        finally:
            if os.path.exists(LOCK):
                os.remove(LOCK)
    ordered = {}
    # (--maps45: only its own sheets; remaking the others from a results.json without their screenshots blanked them)
    only = "_maps45" if "--maps45" in sys.argv else "_loadout" if "--loadout" in sys.argv else None
    for k, *_ in DEVICES:
        for kk in ((k + only,) if only else (k, k + "_plaza")):
            if kk in results:
                ordered[kk] = results[kk]
    sheets(ordered, overview=not only)


if __name__ == "__main__":
    main()
