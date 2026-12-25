"""Pictures of every live art asset as the game shows it (test/gallery): Studio loads the uploaded models, paints and
icons through the game's own ArtService in a run's light; this script grabs the Studio window and matches each picture
to its view by the bar code the client draws.

  python scripts/asset_gallery.py <name> [--parts "models sets icons used"] [--only <model,model,...>] [--trials <file.json>]

--trials shows pieces that are not uploaded: a list of {name, like (the live model it stands for), texture, mesh, size}
with files on this computer (mesh from art/blender/mesh_text.py; without mesh the live shape wears the new paint). The
files are lent to Studio's content folder for the run and taken out again.

Output: reviews/gallery/<name>/<asset>-<sides|phone|worn...>.png, icon pages icons-<n>.png and views.json.
"phone" pictures are cut to a phone's 19.5:9 and made as small as a phone draws them (844 px wide).
Takes the one shared Studio lock, closes only the Studio it opened, never uploads or publishes anything."""
import ctypes
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import time

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import device_pass  # noqa: E402  (its lock and its PrintWindow grab)

NAME = "htd-film-pc-hq-gallery"
BITS, CELL = 12, 16


def arg(flag, default=None):
    return sys.argv[sys.argv.index(flag) + 1] if flag in sys.argv else default


def lent():
    return os.path.join(os.path.dirname(device_pass.studio_exe()), "content", "htd_trials")


def find_view(im):
    """the 3D view's box in the window: from the three magenta corner squares"""
    import numpy as np
    a = np.asarray(im).astype(int)
    m = (a[:, :, 0] > 235) & (a[:, :, 1] < 25) & (a[:, :, 2] > 235)
    ys, xs = np.where(m)
    if len(xs) < CELL * CELL * 2:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def read_code(im, box):
    x0, _, _, y1 = box
    code = 0
    for i in range(BITS):
        p = im.getpixel((x0 + CELL * (i + 1) + CELL // 2, y1 - CELL // 2))
        if min(p) > 200:
            code |= 1 << i
        elif max(p) > 60:
            return None
    return code


def main():
    take = sys.argv[1]
    out = os.path.join(ROOT, "reviews", "gallery", take)
    os.makedirs(out, exist_ok=True)
    device_pass.take_lock()
    proc = None
    try:
        attrs = {"GalleryParts": arg("--parts", "models sets icons")}
        if arg("--only"):
            attrs["GalleryOnly"] = arg("--only")
        if arg("--art"):
            attrs["GalleryLive"] = True
        if arg("--settle"):
            attrs["GallerySettle"] = float(arg("--settle"))
        if arg("--wait"):
            attrs["GalleryWait"] = float(arg("--wait"))
        if arg("--trials"):
            os.makedirs(lent(), exist_ok=True)
            list_ = json.load(open(arg("--trials")))
            for t in list_:
                for k in ("mesh", "glow", "texture"):
                    if t.get(k) and not t[k].startswith("rbxassetid:"):     # (a new mesh in its live paint)
                        # (Studio keeps files by name: a fresh name for every run)
                        name = "%d_%s" % (time.time(), os.path.basename(t[k]))
                        shutil.copy(os.path.join(ROOT, t[k]), os.path.join(lent(), name))
                        t[k] = "rbxasset://htd_trials/" + name
            attrs["GalleryTrials"] = json.dumps(list_)
        text = open(os.path.join(ROOT, "test", "gallery.project.json"), encoding="utf-8").read().replace(
            '"ReplicatedStorage": {', '"ReplicatedStorage": { "$attributes": %s,' % json.dumps(attrs), 1)
        project = os.path.join(ROOT, "test", "gallery-run.project.json")
        open(project, "w", encoding="utf-8").write(text)
        os.makedirs(os.path.join(ROOT, "tools"), exist_ok=True)
        place = os.path.join(ROOT, "tools", NAME + ".rbxl")
        # --art <git ref>: the pieces of that version (origin/main: as they are live) in today's photo rig
        table = os.path.join(ROOT, "src", "shared", "Art.luau")
        kept = open(table, "rb").read()
        try:
            if arg("--art"):
                open(table, "wb").write(subprocess.run(["git", "-C", ROOT, "show", arg("--art") + ":src/shared/Art.luau"],
                                                       check=True, capture_output=True).stdout)
            subprocess.run([os.path.join(ROOT, "tools", "rojo.exe"), "build", project, "-o", place], check=True)
        finally:
            open(table, "wb").write(kept)
        os.remove(project)
        shutil.copy(os.path.join(ROOT, "test", "film", "HTD_Film.plugin.lua"),
                    os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Plugins\HTD_Film.lua"))
        logs = os.path.expandvars(r"%LOCALAPPDATA%\Roblox\logs\*Studio*.log")
        before = set(glob.glob(logs))
        proc = subprocess.Popen([device_pass.studio_exe(), place])
        path = None
        end = time.time() + 120
        while not path and time.time() < end:
            time.sleep(1)
            new = [p for p in glob.glob(logs) if p not in before]
            path = max(new, key=os.path.getmtime) if new else None
        if not path:
            raise SystemExit("no Studio log")

        # (device_pass.print_window finds the window by "htd-devices-<key>": the same grab, by this place's name)
        views, saved, box, raw = {}, {}, None, os.path.join(ROOT, "tools", "gallery_raw.png")
        shown, touched = 0, time.time()
        end = time.time() + float(arg("--limit", "5400"))
        while time.time() < end:
            log = open(path, encoding="utf-8", errors="ignore").read()
            lines = [re.sub(r"^.*?\[GALLERY\]", "[GALLERY]", l) for l in log.splitlines() if "[GALLERY]" in l]
            for l in lines[shown:]:
                m = re.match(r"\[GALLERY\] VIEW (\d+) (\S+) (\S+)", l)
                if m:
                    views[int(m.group(1))] = (m.group(2), m.group(3))
                else:
                    print(l[:1500], flush=True)
            shown = len(lines)
            if any("[GALLERY] DONE" in l for l in lines) or "play test finished" in log:
                break
            if time.time() - touched > 300:
                touched = time.time()
                open(device_pass.LOCK, "w").write("asset gallery %s" % time.strftime("%Y-%m-%dT%H:%M:%S"))
            try:
                grab(raw)
            except RuntimeError:
                time.sleep(1)
                continue
            im = Image.open(raw).convert("RGB")
            found = find_view(im)
            if not found:
                time.sleep(0.2)
                continue
            box = found
            code = read_code(im, box)
            if code and code not in saved:
                saved[code] = os.path.join(out, "_%04d.png" % code)
                view = im.crop((box[0], box[1], box[2], box[3]))
                view.save(saved[code])
        print("views", len(views), "pictures", len(saved), "view box", box, flush=True)
        errors = [l[-240:] for l in log.splitlines() if "FLog::CreatorError" in l or "Art: could not load" in l]
        print("errors", len(errors), *errors[:15], sep="\n  ")
    finally:
        if proc:
            proc.kill()
        if arg("--trials") and os.path.isdir(lent()):
            time.sleep(2)
            shutil.rmtree(lent(), ignore_errors=True)
        if os.path.exists(device_pass.LOCK) and re.match("asset gallery|device pass", open(device_pass.LOCK).read()):
            os.remove(device_pass.LOCK)
    finish(out, views, saved)


def finish(out, views, saved):
    index = json.load(open(os.path.join(out, "views.json"))) if os.path.exists(os.path.join(out, "views.json")) else {}
    page = 0
    for code, (name, kind) in sorted(views.items()):
        if kind == "icons":
            page += 1
            key = "icons-%02d" % page
        else:
            key = "%s-%s" % (name, kind)
        if code not in saved:
            print("no picture of", key)
            continue
        im = Image.open(saved[code]).convert("RGB")
        w, h = im.size
        if kind in ("phone", "wornphone"):
            tall = round(w * 9 / 19.5)
            im = im.crop((0, (h - tall) // 2, w, (h - tall) // 2 + tall)).resize((844, 390), Image.LANCZOS)
        else:
            im = im.crop((CELL, CELL, w - CELL, h - CELL))
        im.save(os.path.join(out, key + ".png"))
        os.remove(saved[code])
        index[key] = {"asset": name, "kind": kind}
    json.dump(index, open(os.path.join(out, "views.json"), "w"), indent=1)
    print("saved", len(index), "in", out)


def grab(path):
    """device_pass.print_window for this place's window (PrintWindow sees the GPU-drawn view behind other windows)"""
    title = os.path.join(ROOT, "tools", NAME + ".rbxl") + " - Roblox Studio"
    if not ctypes.windll.user32.FindWindowW(None, title):
        raise RuntimeError("no window")
    print_window(path, title)


def print_window(path, title):
    from ctypes import wintypes
    u, g = ctypes.windll.user32, ctypes.windll.gdi32
    u.SetProcessDPIAware()
    hwnd = u.FindWindowW(None, title)
    if not getattr(print_window, "sized", False):
        # (a fixed size, not in front: the view is about 1500 px wide, without taking the screen from the person)
        u.ShowWindow(hwnd, 4)
        u.SetWindowPos(hwnd, 1, 0, 0, 1900, 1040, 0x0010)
        print_window.sized = True
        time.sleep(1)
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


if __name__ == "__main__":
    main()
