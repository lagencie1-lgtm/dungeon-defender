"""Measures every live model's mesh and every placed model in Studio (test/audit), the numbers
behind the 20 asset cycles (Lemp 2026-12-25).

  python scripts/asset_audit.py meshes [--only a,b]   every live mesh -> tools/audit/meshes.txt
  python scripts/asset_audit.py places                the Outpost and the five maps -> tools/audit/places.txt
  python scripts/asset_audit.py plaza                 the Trading Plaza -> tools/audit/plaza.txt

Takes the one shared Studio lock, closes only the Studio it opened."""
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
import device_pass  # noqa: E402

OUT = os.path.join(ROOT, "tools", "audit")
NAME = "htd-film-pc-audit"


def main():
    what = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    attrs = {"AuditParts": "meshes" if what == "meshes" else "places"}
    if "--only" in sys.argv:
        attrs["AuditOnly"] = sys.argv[sys.argv.index("--only") + 1]
    tree = json.load(open(os.path.join(ROOT, "test", "audit.project.json")))
    tree["tree"]["ReplicatedStorage"]["$attributes"] = attrs
    if what == "plaza":
        tree["tree"]["ReplicatedStorage"]["PlazaPreview"] = {"$className": "Folder"}
    device_pass.take_lock()
    proc = None
    try:
        project = os.path.join(ROOT, "test", "audit-run.project.json")
        json.dump(tree, open(project, "w"))
        place = os.path.join(ROOT, "tools", NAME + ".rbxl")
        subprocess.run([os.path.join(ROOT, "tools", "rojo.exe"), "build", project, "-o", place], check=True)
        os.remove(project)
        shutil.copy(os.path.join(ROOT, "test", "film", "HTD_Film.plugin.lua"), os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Plugins\HTD_Film.lua"))
        logs = os.path.expandvars(r"%LOCALAPPDATA%\Roblox\logs\*Studio*.log")
        before = set(glob.glob(logs))
        proc = subprocess.Popen([device_pass.studio_exe(), place])
        path, end, shown, text, lines = None, time.time() + 5400, 0, "", []
        while time.time() < end:
            time.sleep(1)
            if not path:
                new = [p for p in glob.glob(logs) if p not in before]
                path = max(new, key=os.path.getmtime) if new else None
                continue
            os.utime(device_pass.LOCK)
            text = open(path, encoding="utf-8", errors="ignore").read()
            lines = [re.sub(r"^.*?\[AUDIT\]", "[AUDIT]", l) for l in text.splitlines() if "[AUDIT]" in l]
            for l in lines[shown:]:
                if not l.startswith(("[AUDIT] MESH", "[AUDIT] PLACE")):
                    print(l[:400], flush=True)
            shown = len(lines)
            if any("[AUDIT] DONE" in l for l in lines) or "play test finished" in text:
                break
        open(os.path.join(OUT, what + ".txt"), "w", encoding="utf-8").write("\n".join(l[8:] for l in lines if l.startswith(("[AUDIT] MESH", "[AUDIT] PLACE"))))
        errors = [l[-260:] for l in text.splitlines() if "FLog::CreatorError" in l]
        print("errors", len(errors), *errors[:10], sep="\n  ")
    finally:
        if proc:
            proc.kill()
        if os.path.exists(device_pass.LOCK) and "device pass" in open(device_pass.LOCK).read():
            os.remove(device_pass.LOCK)


if __name__ == "__main__":
    main()
