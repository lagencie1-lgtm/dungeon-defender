"""Tutorial pass: a brand-new player plays the first-minute tutorial in Studio's Device Emulator, with a picture and
the device pass's screen checks at each step (Outpost, Build, BuildPick, StartWave, Sword, End).

  python scripts/tutorial_pass.py iphone_new pc_laptop

Pictures: reviews/tutorial/<device>/<step>.png (+ .jpg). Reuses scripts/device_pass.py (Studio lock, connector shots).
"""
import json
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import device_pass as dp  # noqa: E402

dp.OUT = os.path.join(dp.ROOT, "reviews", "tutorial")


def project(key, sim, inputs, plaza=False):
    place = dp.os.path.join(dp.TOOLS, "htd-devices-%s.rbxl" % key)
    marker = {"$className": "RemoteEvent", "$attributes": {"Device": key, "SimDevice": sim, "Input": inputs, "Hold": 3}}
    shared = {"Shared": {"$path": "../src/shared"}, "DeviceTest": marker}
    if inputs == "pad":
        shared["GamepadTest"] = {"$className": "Folder"}
    if inputs == "touch":
        shared["MobileTest"] = {"$className": "Folder"}
    tree = {"name": "htd-devices-" + key, "tree": {
        "$className": "DataModel",
        "ReplicatedStorage": shared,
        "ServerScriptService": {"Server": {"$path": "../src/server"},
                                "TutorialServer": {"$path": "../test/tutorial/Tutorial.server.luau"}},
        "StarterPlayer": {"StarterPlayerScripts": {
            "Client": {"$path": "../src/client"},
            "DevicesClient": {"$path": "../test/devices/Devices.client.luau"},
            "TutorialHelper": {"$path": "../test/tutorial/TutorialHelper.client.luau"}}},
        "MaterialService": {"$path": "../src/materials"}}}
    path = os.path.join(dp.TOOLS, "htd-devices-%s.project.json" % key)
    with open(path, "w") as f:
        json.dump(tree, f, indent=1)
    subprocess.run([os.path.join(dp.TOOLS, "rojo.exe"), "build", path, "-o", place], check=True)
    return place


dp.project = project
dp.sheets = lambda results, **kw: None
if __name__ == "__main__":
    dp.main()
