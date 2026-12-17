"""Roblox developer products through Open Cloud (the key in tools/roblox-api-key.txt, never printed; the universe in
scripts/publish.json). Used 2026-12-09 for the 12 themed tower skins (Store.ThemeSkinProducts).
  python scripts/devproducts.py list
  python scripts/devproducts.py create "<name>" <robux> "<description>"   (makes a NEW product each time: check the list first)
  python scripts/devproducts.py gear-sets   (2026-12-15: the 40 set pieces + 8 full sets, GearLooks.SetPrices; skips
      names that already exist, then prints the Store.GearLookProducts table to paste into src/shared/Store.luau)"""
import json, re, sys, urllib.request, urllib.error, uuid
key = open("tools/roblox-api-key.txt").read().strip()
u = json.load(open("scripts/publish.json"))["universeId"]
base = "https://apis.roblox.com/developer-products/v2/universes/%s/developer-products" % u
def call(method, url, body=None, ctype=None):
    req = urllib.request.Request(url, data=body, method=method, headers={"x-api-key": key, **({"Content-Type": ctype} if ctype else {})})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.status, r.read().decode()
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:400]
if sys.argv[1] == "list":
    s, t = call("GET", base + "/creator?pageSize=50")
    print(s); print(t[:3000])
elif sys.argv[1] == "create":
    name, price, desc = sys.argv[2], sys.argv[3], sys.argv[4]
    b = uuid.uuid4().hex
    parts = []
    for k, v in (("name", name), ("description", desc), ("price", price), ("isForSale", "true")):
        parts.append("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % (b, k, v))
    body = ("".join(parts) + "--%s--\r\n" % b).encode()
    s, t = call("POST", base, body, "multipart/form-data; boundary=" + b)
    print(s); print(t[:1000])

elif sys.argv[1] == "gear-sets":
    # prices and set names straight from the Luau source, so this never drifts from the game
    looks = open("src/shared/GearLooks.luau", encoding="utf-8").read()
    sets = re.findall(r'\{ Id = "(\w+)", Name = "([^"]+)"', looks.split("GearLooks.Sets = {", 1)[1].split("\n}\n", 1)[0])
    prices = dict(re.findall(r'(\w+) = \{ Gems = \d+, Robux = (\d+)', looks))
    set_robux = re.search(r"GearLooks.SetRobux = (\d+)", looks).group(1)
    pieces = {"Swords": "weapons", "ArmorSkins": "armor", "HelmSkins": "helm", "BootSkins": "boots", "AmuletSkins": "amulet"}
    wanted = []
    for set_id, name in sets:
        wanted.append(("Set" + set_id, name + " full set", set_robux,
                       "The whole " + name + " look: weapons, armor, helm, boots, amulet and the matching defender and pet looks. Looks only."))
        for slot, word in pieces.items():
            wanted.append(("Look" + slot + set_id, name + " " + word, prices[slot], "The " + name + " " + word + " look. Looks only, your stats stay."))
    existing, cursor = {}, ""
    while True:
        s, t = call("GET", base + "/creator?pageSize=50" + ("&cursor=" + cursor if cursor else ""))
        if s != 200:
            print("list failed", s, t); sys.exit(1)
        page = json.loads(t, strict=False)
        for prod in page.get("developerProductsList", page.get("developerProducts", [])):
            existing[prod.get("name") or prod.get("Name")] = prod.get("productId") or prod.get("ProductId") or prod.get("id")
        cursor = page.get("nextPageCursor") or ""
        if not cursor:
            break
    ids = {}
    # (2026-12-16: the loop variable was called `key` and replaced the API key: every create sent a product name as
    # the key, "401 Invalid API Key")
    for pkey, name, price, desc in wanted:
        if name in existing:
            ids[pkey] = existing[name]; continue
        b = uuid.uuid4().hex
        parts = ["--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % (b, k, v)
                 for k, v in (("name", name), ("description", desc), ("price", price), ("isForSale", "true"))]
        # (2026-12-16, after the bad-key bug below: Open Cloud allows 3 creates a second; 429 means wait, the
        # same key made one at a time fine) a pause between creates, and a few tries with a longer wait on 401/429
        import time
        for attempt in range(5):
            time.sleep(0.5 + 10 * attempt)
            s, t = call("POST", base, ("".join(parts) + "--%s--\r\n" % b).encode(), "multipart/form-data; boundary=" + b)
            if s not in (401, 429):
                break
        if s not in (200, 201):
            print("create failed", pkey, s, t); continue
        made = json.loads(t)
        ids[pkey] = made.get("productId") or made.get("id")
    print("Store.GearLookProducts = {")
    for pkey, *_ in wanted:
        print("\t%s = %s," % (pkey, ids.get(pkey, 0)))
    print("}")
