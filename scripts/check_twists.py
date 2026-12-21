"""Offline check of difficulty twists, leak damage and the early-call bonus (no Studio needed).

Bundles src/shared/Config.luau, SoundIds.luau and Twists.luau into one Luau file (the luau CLI can't read files),
then runs scripts/check_twists.luau on it. Prints [TWISTCHECK] OK or FAILED; exit code 1 on a failure.
Needs the luau CLI (github.com/luau-lang/luau releases): on PATH, in tools/, or LUAU=path.
"""
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODULES = ["SoundIds", "Config", "Twists"]

PRELUDE = """
local function value(...) return { ... } end
Color3 = { fromRGB = value, new = value }
Vector3 = { new = function(x, y, z) return { X = x or 0, Y = y or 0, Z = z or 0 } end }
Vector2 = { new = function(x, y) return { X = x or 0, Y = y or 0 } end }
local sources, loaded = {}, {}
function LoadShared(name)
\tif loaded[name] == nil then
\t\tlocal fake = { Parent = setmetatable({}, { __index = function(_, k) return k end }) }
\t\tloaded[name] = assert(sources[name], "no module " .. tostring(name))(fake, LoadShared)
\tend
\treturn loaded[name]
end
"""


def luau_cli():
    for candidate in (os.environ.get("LUAU"), shutil.which("luau"), os.path.join(ROOT, "tools", "luau.exe"),
                      os.path.join(ROOT, "tools", "luau")):
        if candidate and os.path.exists(candidate):
            return candidate
    sys.exit("luau CLI not found (download luau from github.com/luau-lang/luau/releases into tools/)")


def main():
    parts = [PRELUDE]
    for name in MODULES:
        with open(os.path.join(ROOT, "src", "shared", name + ".luau"), encoding="utf-8") as f:
            body = f.read()
        parts.append("sources[%r] = function(script, require)\n%s\nend\n" % (name, body))
    with open(os.path.join(ROOT, "scripts", "check_twists.luau"), encoding="utf-8") as f:
        parts.append("do\n" + f.read() + "\nend\n")
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8") as out:
        out.write("\n".join(parts))
        bundle = out.name
    try:
        result = subprocess.run([luau_cli(), bundle], capture_output=True, text=True)
    finally:
        os.unlink(bundle)
    print(result.stdout, end="")
    print(result.stderr, end="", file=sys.stderr)
    sys.exit(0 if result.returncode == 0 and "[TWISTCHECK] OK" in result.stdout else 1)


if __name__ == "__main__":
    main()
