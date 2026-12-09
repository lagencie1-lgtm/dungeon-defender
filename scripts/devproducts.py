"""Roblox developer products through Open Cloud (the key in tools/roblox-api-key.txt, never printed; the universe in
scripts/publish.json). Used 2026-12-09 for the 12 themed tower skins (Store.ThemeSkinProducts).
  python scripts/devproducts.py list
  python scripts/devproducts.py create "<name>" <robux> "<description>"   (makes a NEW product each time: check the list first)"""
import json, sys, urllib.request, urllib.error, uuid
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
