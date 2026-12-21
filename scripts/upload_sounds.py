"""Uploads the sounds in art/sounds (*.wav made from code, *.ogg cut by art/sounds/sfx.py) to Roblox as Audio
(Open Cloud) and prints the ids. Ids and file hashes are kept in art/sounds/ids.json; an unchanged file is not
uploaded again. The ids are also written to src/shared/SoundIds.luau, which Config.Sounds reads.

  python scripts/upload_sounds.py            every .wav and .ogg in art/sounds
  python scripts/upload_sounds.py pet_dig    only these

Roblox lets an account upload a limited number of audio files every 30 days (more with a verified ID); a refused
upload prints FAILED and the rest go on, so running it again later finishes the list.
"""
import glob
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = os.path.join(ROOT, "art", "sounds")
STORE = os.path.join(D, "ids.json")
KEY = open(os.path.join(ROOT, "tools", "roblox-api-key.txt")).read().strip()
UNIVERSE = json.load(open(os.path.join(ROOT, "scripts", "publish.json")))["universeId"]


def api(method, url, data=None, headers=None):
    req = urllib.request.Request(url, data=data, method=method, headers={"x-api-key": KEY, **(headers or {})})
    with urllib.request.urlopen(req) as r:
        return json.loads(r.read() or b"{}")


def main():
    store = json.load(open(STORE)) if os.path.exists(STORE) else {}
    owner = api("GET", f"https://apis.roblox.com/cloud/v2/universes/{UNIVERSE}").get("user", "").split("/")[-1]
    files = {os.path.basename(p)[:-4]: p for p in sorted(glob.glob(os.path.join(D, "*.wav")) + glob.glob(os.path.join(D, "*.ogg")))}
    names = sys.argv[1:] or sorted(files)
    for name in names:
        path = files[name]
        ext = path[-3:]
        digest = hashlib.sha1(open(path, "rb").read()).hexdigest()[:16]
        if store.get(name, {}).get("hash") == digest:
            print(name, store[name]["id"], "(unchanged)")
            continue
        request = {"assetType": "Audio", "displayName": "HTD " + name, "description": "Heroes Tower Defense sound",
                   "creationContext": {"creator": {"userId": owner}}}
        boundary = "----htdsnd" + str(int(time.time() * 1000))
        body = (f"--{boundary}\r\nContent-Disposition: form-data; name=\"request\"\r\n\r\n{json.dumps(request)}\r\n"
                f"--{boundary}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{name}.{ext}\"\r\n"
                f"Content-Type: audio/{ext}\r\n\r\n").encode() + open(path, "rb").read() + f"\r\n--{boundary}--\r\n".encode()
        try:
            op = api("POST", "https://apis.roblox.com/assets/v1/assets", body, {"Content-Type": "multipart/form-data; boundary=" + boundary})
            for _ in range(90):
                done = api("GET", "https://apis.roblox.com/assets/v1/" + op["path"])
                if done.get("done"):
                    break
                time.sleep(2)
            asset = str(done["response"]["assetId"])
        except urllib.error.HTTPError as e:
            print("FAILED", name, e.code, e.read()[:300])
            continue
        store[name] = {"id": asset, "hash": digest}
        json.dump(store, open(STORE, "w"), indent=1)
        print(name, asset)
    write_luau(store)


def write_luau(store):
    lines = ["-- Written by scripts/upload_sounds.py: the Roblox ids of the uploaded sound files (art/sounds/<name>.ogg).",
             "-- Config.Sounds reads it; a file with no id yet keeps its old engine sound or stays silent.", "return {"]
    for name in sorted(store):
        lines.append(f'\t{name} = "rbxassetid://{store[name]["id"]}",')
    lines.append("}")
    open(os.path.join(ROOT, "src", "shared", "SoundIds.luau"), "w", newline="\n").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
