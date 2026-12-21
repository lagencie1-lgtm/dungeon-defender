"""Uploads the game-ready Tripo models (towers, pets, gear, faction set pieces) to Roblox as NEW assets (never a new
version of a live id) and records the ids in art/tripo/game_ids.json; `wire` then writes them into src/shared/Art.luau.
Each entry: one Model (fbx) and its paint as a Decal (shrunk to 1024, Roblox's largest texture).
Needs the Open Cloud key in tools/roblox-api-key.txt (asset read + write). Resumable: entries already in game_ids.json
are skipped.
  python art/tripo/game_upload.py list            what would go up
  python art/tripo/game_upload.py upload [name..] upload (all, or the named entries)
  python art/tripo/game_upload.py wire            write the ids into Art.luau (Models + Textures)
"""
import json
import os
import sys
import time
import urllib.error
import urllib.request

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
ART = os.path.join(ROOT, "src", "shared", "Art.luau")
IDS = os.path.join(HERE, "game_ids.json")
WORK = os.path.join(ROOT, "tools", "art-upload", "tripo")
SETS = ["Brambleguard", "Cinderforge", "Rimewarden", "Riftkeeper", "Hearthwatch", "Lanternwood", "Moonstone", "Suncrest"]
TOWERS = ["tower_ranger_l1", "tower_ranger_l2", "tower_ranger_l3", "tower_ballista_l1", "tower_ballista_l2",
          "tower_flame_l1", "tower_flame_l2", "tower_flame_l3", "tower_frost_l1", "tower_frost_l2", "tower_frost_l3",
          "tower_storm_l1", "tower_storm_l2", "tower_storm_l3",
          # (2026-12-16, Lemp "yes do all": the Hex Lantern's three Tripo looks from the 2026-12-06 batch, Body only)
          "tower_lantern_l1", "tower_lantern_l2", "tower_lantern_l3"]
# (2026-12-18, Lemp "add a lot of towers to our game": the loadout batch's fifteen Tripo looks, Body only)
TOWERS += ["tower_%s_l%d" % (k, l) for k in ("well", "drum", "catapult", "bloom", "sower") for l in (1, 2, 3)]
# (the second batch: Sun Prism, Gale Totem, Hornet Hive and Guard Post, three looks each)
TOWERS += ["tower_%s_l%d" % (k, l) for k in ("prism", "gale", "hive", "guard") for l in (1, 2, 3)]
# the moving part of each tower (it wears the same paint: ArtService paints a Skin_ part only with its own entry)
TOWER_PART = {"tower_ballista_l1": "barrel", "tower_ballista_l2": "barrel", "tower_flame_l1": "barrel",
              "tower_flame_l2": "barrel", "tower_flame_l3": "barrel", "tower_frost_l1": "roof", "tower_frost_l2": "roof",
              "tower_frost_l3": "roof"}
PETS = {"pet_slimey": "tripo", "pet_leafling": "tripo", "pet_stonepup": "tripo", "pet_mosskitten": "tripo",
        "pet_glowbug": "tripo", "pet_emberfox": "tripo", "pet_minigolem": "tripo", "pet_babydragon": "tripo",
        "pet_crystalowl": "tripo", "pet_starunicorn": "img", "pet_phoenix": "tripo", "pet_voiddrake": "img"}
GEAR = ["bow", "chestplate", "crown", "goggles", "hat_wizard", "helm", "hood", "mail", "pack", "quiver", "staff",
        "sword_great", "sword_long", "sword_twin", "tunic", "wrench"]


def manifest():
    out = []
    for n in TOWERS:
        g = os.path.join(HERE, n, "game")
        lab = "img" if n == "tower_frost_l2" else "tripo"
        keys = ["paint_" + n] + (["paint_%s_%s" % (n, TOWER_PART[n])] if n in TOWER_PART else [])
        out.append({"name": n, "fbx": os.path.join(g, "final.fbx"), "paint": os.path.join(g, lab + "_paint.png"),
                    "keys": keys})
    for n, lab in PETS.items():
        g = os.path.join(HERE, n, "game")
        out.append({"name": n, "fbx": os.path.join(g, lab + ".fbx"), "paint": os.path.join(g, lab + "_paint.png"),
                    "keys": ["paint_" + n]})
    for k in GEAR:
        g = os.path.join(HERE, "gear_" + k, "game")
        out.append({"name": "gear_" + k, "fbx": os.path.join(g, "final.fbx"), "paint": os.path.join(g, "final_paint.png"),
                    "keys": ["paint_gear_" + k]})
    for s in SETS:
        d = os.path.join(HERE, "sets", s)
        for k in sorted(os.listdir(d)):
            g = os.path.join(d, k, "game")
            if os.path.exists(os.path.join(g, "final.fbx")):
                n = "gear_%s_%s" % (k, s.lower())
                out.append({"name": n, "fbx": os.path.join(g, "final.fbx"),
                            "paint": os.path.join(g, "final_paint.png"), "keys": ["paint_" + n]})
    # tower skins (art/tripo/skins/<Theme>/<tower>, skin_game.py): "<tower>_<theme>", the same parts as the tower
    for theme in ("Frostfall", "Scrapworks"):
        d = os.path.join(HERE, "skins", theme)
        if not os.path.isdir(d):
            continue
        for t in sorted(os.listdir(d)):
            g = os.path.join(d, t, "game")
            pj = os.path.join(g, "final_parts.json")
            if t.startswith("_") or not os.path.exists(pj):
                continue
            n = "%s_%s" % (t, theme.lower())
            parts = [k for k in json.load(open(pj))["parts"] if k.startswith("Skin_")]
            out.append({"name": n, "fbx": os.path.join(g, "final.fbx"), "paint": os.path.join(g, "tripo_paint.png"),
                        "keys": ["paint_" + n] + ["paint_%s_%s" % (n, k[5:].lower()) for k in sorted(parts)]})
    # hub props (Lemp 2026-12-16): the Training Knight by the forge (Config.Enemies.TrainingKnight Model)
    g = os.path.join(HERE, "training_dummy", "game")
    if os.path.exists(os.path.join(g, "t2m.fbx")):
        out.append({"name": "hub_training_dummy", "fbx": os.path.join(g, "t2m.fbx"),
                    "paint": os.path.join(g, "t2m_paint.png"), "keys": ["paint_hub_training_dummy"]})
    # the Outpost blacksmith at the forge's anvil (Lemp 2026-12-17 "make the smith"; HubLayout.Smith)
    g = os.path.join(HERE, "keep_smith", "game")
    if os.path.exists(os.path.join(g, "t2m.fbx")):
        out.append({"name": "keep_smith", "fbx": os.path.join(g, "t2m.fbx"),
                    "paint": os.path.join(g, "t2m_paint.png"), "keys": ["paint_keep_smith"]})
    # summoned units' own looks (Lemp 2026-12-16 "upload them now"): art/tripo/units/<Unit>/<level look>, made like the
    # skins; "<level look>_<unit id lower>" (Units.LookName), the same parts as the level look
    d = os.path.join(HERE, "units")
    for u in sorted(os.listdir(d)) if os.path.isdir(d) else []:
        for t in sorted(os.listdir(os.path.join(d, u))):
            g = os.path.join(d, u, t, "game")
            pj = os.path.join(g, "final_parts.json")
            if t.startswith("_") or not os.path.exists(pj):
                continue
            n = "%s_%s" % (t, u.lower())
            parts = [k for k in json.load(open(pj))["parts"] if k.startswith("Skin_")]
            out.append({"name": n, "fbx": os.path.join(g, "final.fbx"), "paint": os.path.join(g, "tripo_paint.png"),
                        "keys": ["paint_" + n] + ["paint_%s_%s" % (n, k[5:].lower()) for k in sorted(parts)]})
    # the Rare and Epic units' rarity banners (art/blender/mastery_banner.py, painted with prop_paint): one paint on the
    # cloth and pole, the silver fittings are a flat colour
    for tier in ("rare", "epic"):
        n = "unit_banner_" + tier
        out.append({"name": n, "fbx": os.path.join(ROOT, "art", "models", n + ".fbx"),
                    "paint": os.path.join(ROOT, "art", "models", n + "_paint.png"), "keys": ["paint_" + n]})
    # Codex model round 2026-12-13 (Lemp: "upload them and publish"): the Ranger archer in parts (bow_grip.py option B,
    # one paint for all six painted parts) and the three monsters that won their blind A/B (not in a map yet)
    a = os.path.join(HERE, "ranger_archer", "game", "split")
    out.append({"name": "ranger_archer", "fbx": os.path.join(a, "grip.fbx"), "paint": os.path.join(a, "split_paint_1024.png"),
                "keys": ["paint_ranger_archer_" + p for p in ("head", "body", "arml", "armr", "quiver", "bow")]})
    # (2026-12-19) the Guard Post's guard: one static figure, the kit as it comes from the post step
    for n, lab in (("thunder_roc", "beast"), ("cliff_ogre", "img5"), ("crypt_skeleton", "img5"), ("guard_post_guard", "tripo")):
        g = os.path.join(HERE, n, "game")
        out.append({"name": n, "fbx": os.path.join(g, lab + ".fbx"), "paint": os.path.join(g, lab + "_paint_1024.png"),
                    "keys": ["paint_" + n]})
    # the Raid of the Week (Lemp 2026-12-18 "upload the raid models and pictures"): the five raid bosses and the Raid
    # Seal, solid (one painted Body, like the Storm Roc). Config's OwnModel names them; a "_rigged" one would win later.
    for n in ("raid_goblin_warlord", "raid_forge_colossus", "raid_prism_matriarch", "raid_tempest_wyrm",
              "raid_bone_tyrant", "raid_seal"):
        g = os.path.join(HERE, n, "game")
        out.append({"name": n, "fbx": os.path.join(g, "tripo.fbx"), "paint": os.path.join(g, "tripo_paint_1024.png"),
                    "keys": ["paint_" + n]})
    return out


# the Dec 13 monsters: uploaded, but no map spawns them yet (Map 4 Stormspire Cliffs / Map 5 Sunken Crypt)
UNWIRED = set()   # (the Dec 13 monsters are in Art.luau since maps 4 and 5, 2026-12-15)

KEY = None
UNIVERSE = None


def api(method, url, data=None, headers=None, tries=6):
    for i in range(tries):
        req = urllib.request.Request(url, data=data, method=method, headers={"x-api-key": KEY, **(headers or {})})
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                return json.loads(r.read() or b"{}")
        except urllib.error.HTTPError as e:
            body = e.read()[:300]
            if e.code in (429, 500, 502, 503, 504) and i < tries - 1:
                time.sleep(10 * (i + 1))
                continue
            raise RuntimeError("%s %s: %s" % (e.code, url.split("?")[0], body))
        except (urllib.error.URLError, TimeoutError):
            if i < tries - 1:
                time.sleep(10 * (i + 1))
                continue
            raise


def multipart(request, path, ctype):
    boundary = "----htdtripo" + str(int(time.time() * 1000))
    body = f"--{boundary}\r\nContent-Disposition: form-data; name=\"request\"\r\n\r\n".encode() + json.dumps(request).encode() + b"\r\n"
    body += (f"--{boundary}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{os.path.basename(path)}\"\r\n"
             f"Content-Type: {ctype}\r\n\r\n").encode() + open(path, "rb").read() + b"\r\n"
    body += f"--{boundary}--\r\n".encode()
    return body, "multipart/form-data; boundary=" + boundary


def create(kind, name, path, ctype, owner, desc):
    request = {"assetType": kind, "displayName": ("HTD " + name)[:50], "description": desc,
               "creationContext": {"creator": {"userId": owner}}}
    body, ct = multipart(request, path, ctype)
    op = api("POST", "https://apis.roblox.com/assets/v1/assets", body, {"Content-Type": ct})
    for _ in range(90):
        done = api("GET", "https://apis.roblox.com/assets/v1/" + op["path"])
        if done.get("done"):
            if "response" not in done:
                raise RuntimeError("upload failed: %s" % json.dumps(done)[:300])
            return done["response"]["assetId"]
        time.sleep(2)
    raise RuntimeError("upload did not finish: " + name)


def save(n, rec):
    # merge this entry into the file as it is now (several uploaders can run at once on different entries)
    for _ in range(20):
        try:
            cur = json.load(open(IDS)) if os.path.exists(IDS) else {}
            cur[n] = rec
            tmp = IDS + ".%d.tmp" % os.getpid()
            json.dump(cur, open(tmp, "w"), indent=1)
            os.replace(tmp, IDS)
            return
        except (OSError, ValueError):
            time.sleep(0.3)
    raise RuntimeError("could not save " + n)


def upload(names):
    global KEY, UNIVERSE
    KEY = open(os.path.join(ROOT, "tools", "roblox-api-key.txt")).read().strip()
    UNIVERSE = json.load(open(os.path.join(ROOT, "scripts", "publish.json")))["universeId"]
    owner = api("GET", f"https://apis.roblox.com/cloud/v2/universes/{UNIVERSE}").get("user", "").split("/")[-1]
    ids = json.load(open(IDS)) if os.path.exists(IDS) else {}
    os.makedirs(WORK, exist_ok=True)
    for e in manifest():
        n = e["name"]
        if names and n not in names and not any(g.startswith("group:") and n.startswith(g[6:]) for g in names):
            continue
        ids = json.load(open(IDS)) if os.path.exists(IDS) else {}   # (fresh: other uploaders may run beside this one)
        rec = ids.get(n, {})
        try:
            if not rec.get("paint"):
                small = os.path.join(WORK, n + "_paint.png")
                Image.open(e["paint"]).convert("RGB").resize((1024, 1024), Image.LANCZOS).save(small)
                rec["paint"] = str(create("Decal", n + " paint", small, "image/png", owner, "Heroes Tower Defense paint"))
                save(n, rec)
            if not rec.get("model"):
                rec["model"] = str(create("Model", n, e["fbx"], "model/fbx", owner, "Heroes Tower Defense model"))
                save(n, rec)
            print("ok", n, "model", rec["model"], "paint", rec["paint"], flush=True)
        except Exception as ex:
            print("FAILED", n, ex, flush=True)


def wire():
    ids = json.load(open(IDS))
    full = open(ART, encoding="utf-8").read()

    def set_in(block, key, value, note):
        nonlocal full
        start = full.index(block + " = {")
        end = full.index("\n}", start)
        text = full[start:end]
        import re
        pat = re.compile(r"\n\t" + re.escape(key) + r' = "(\d*)",[^\n]*')
        line = '\n\t%s = "%s",   -- %s' % (key, value, note)
        if pat.search(text):
            old = pat.search(text).group(1)
            if old == value:
                return   # (already wired: keep the line and its "(was ...)" history)
            text = pat.sub(lambda m: '\n\t%s = "%s",   -- %s (was %s)' % (key, value, note, old or "none"), text, count=1)
        else:
            text = text + line
        full = full[:start] + text + full[end:]

    for e in manifest():
        rec = ids.get(e["name"])
        if not rec or not rec.get("model") or not rec.get("paint"):
            continue
        if e["name"] in UNWIRED:
            continue   # (uploaded, ids in game_ids.json; no map has them yet, so phones don't load them)
        unit = e["name"].startswith("unit_banner") or os.sep + "units" + os.sep in e["fbx"]
        day = "2026-12-18" if e["name"].startswith("raid_") else "2026-12-13" if e["name"] == "ranger_archer" else "2026-12-16" if unit or e["name"].startswith("tower_lantern") else "2026-12-08"
        what = "the unit look, Tripo model" if unit else "the Tripo model"
        set_in("Art.Models", e["name"], rec["model"], "(%s: %s, art/tripo/game_ids.json)" % (day, what))
        for k in e["keys"]:
            set_in("Art.Textures", k, rec["paint"], "(%s: the Tripo model's paint)" % day)
    # the kit looks' other part paints (_gold, _props, _silver, the Ranger's _roof...) have no part on a Tripo look:
    # drop them, so ArtService doesn't load paints nobody wears
    import re
    keep = {k for e in manifest() for k in e["keys"]}
    for n in TOWERS:
        if ids.get(n, {}).get("model"):
            for m in re.findall(r"\n\t(paint_" + n + r"_[a-z0-9]+) = \"\d*\",[^\n]*", full):
                if m not in keep:
                    full = re.sub(r"\n\t" + m + r" = \"\d*\",[^\n]*", "", full, count=1)
                    print("dropped", m)
    open(ART, "w", encoding="utf-8").write(full)
    print("wired", len(ids))


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "list":
        for e in manifest():
            ok = os.path.exists(e["fbx"]) and os.path.exists(e["paint"])
            print("ok " if ok else "MISSING", e["name"], e["keys"])
        print(len(manifest()), "entries")
    elif cmd == "upload":
        upload(sys.argv[2:])
    elif cmd == "wire":
        wire()
