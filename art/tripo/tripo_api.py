"""The second Tripo account (Lemp 2026-12-07: "always use this account's credits first"), through Tripo's REST API
with the key in secrets/tripo2/api_key.txt (git-ignored; tools/tripo-api-key.txt also works). Same settings as the
Tripo Studio (MCP) jobs: HD v3.5, 20k faces, detailed texture, no PBR. The key is never printed or logged.

  python art/tripo/tripo_api.py balance                    prints the balance (credits) or "no key"
  python art/tripo/tripo_api.py can <job>                  exit 0 when the balance covers <job> (model|rig)
  python art/tripo/tripo_api.py image <png> <dir> [label]  image -> model, saves <dir>/<label>_tripo.glb or tripo.glb
  python art/tripo/tripo_api.py multiview <dir> <front> <left> <back> <right|-> [label]
  python art/tripo/tripo_api.py rig <dir> <task_id> <topology> [label]  saves <dir>/<label>_rigged.glb
Every job appends "account: tripo2 (API key)" with the task id to <dir>/log.md.
Rule: run `can model` first; when it fails (no key or too few credits), use the Tripo MCP (first account) instead.
"""
import datetime
import json
import mimetypes
import os
import sys
import time
import urllib.error
import urllib.request
import uuid

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
KEYS = [os.path.join(ROOT, "secrets", "tripo2", "api_key.txt"), os.path.join(ROOT, "tools", "tripo-api-key.txt"),
        os.path.join(ROOT, "secrets", "tripo2", "tripo-api-key.txt")]
API = "https://api.tripo3d.ai/v2/openapi"
VERSIONS = ["v3.5-20261108", "v3.1-20260211"]   # (the first one the API accepts; logged)
SETTINGS = dict(texture=True, pbr=False, texture_quality="detailed", face_limit=20000)
COST = {"model": 80, "rig": 30}                   # credits a job needs at most (HD textured detailed ~40-60, rig ~25)


def key():
    # (the key may also be dropped in tools/tripo-api-key.txt: it is moved to the secrets folder)
    if not os.path.exists(KEYS[0]) and os.path.exists(KEYS[1]):
        os.makedirs(os.path.dirname(KEYS[0]), exist_ok=True)
        os.replace(KEYS[1], KEYS[0])
    for p in KEYS:
        if os.path.exists(p):
            k = open(p, encoding="utf-8").read().strip()
            if k:
                return k
    return None


def call(method, path, body=None, files=None):
    k = key()
    if not k:
        raise SystemExit("no key")
    headers = {"Authorization": "Bearer " + k, "User-Agent": "tripo-client/1.0", "Accept": "application/json"}
    data = None
    if files:
        b = uuid.uuid4().hex
        parts = []
        for name, fp in files.items():
            ct = mimetypes.guess_type(fp)[0] or "application/octet-stream"
            parts.append((f"--{b}\r\nContent-Disposition: form-data; name=\"{name}\"; filename=\"{os.path.basename(fp)}\"\r\n"
                          f"Content-Type: {ct}\r\n\r\n").encode() + open(fp, "rb").read() + b"\r\n")
        data = b"".join(parts) + f"--{b}--\r\n".encode()
        headers["Content-Type"] = "multipart/form-data; boundary=" + b
    elif body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(API + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            j = json.loads(r.read())
    except urllib.error.HTTPError as e:
        try:
            j = json.loads(e.read())
        except Exception:
            j = {"code": e.code, "message": str(e)}
    return j


def balance():
    j = call("GET", "/user/balance")
    if j.get("code") != 0:
        raise SystemExit(f"balance failed: code {j.get('code')} {j.get('message', '')[:120]}")
    return float(j["data"]["balance"])


def upload(fp):
    for path in ("/upload/sts", "/upload"):
        j = call("POST", path, files={"file": fp})
        if j.get("code") == 0:
            d = j["data"]
            return d.get("image_token") or d.get("file_token")
    raise SystemExit(f"upload failed: code {j.get('code')} {j.get('message', '')[:120]}")


def ftype(fp):
    return "jpg" if fp.lower().endswith((".jpg", ".jpeg")) else "webp" if fp.lower().endswith(".webp") else "png"


def submit(body):
    """submits with the first model version the API accepts"""
    last = None
    for v in VERSIONS if "model_version" not in body else [body["model_version"]]:
        j = call("POST", "/task", dict(body, model_version=v) if body["type"] != "animate_rig" else body)
        if j.get("code") == 0:
            return j["data"]["task_id"], v
        last = j
        if body["type"] == "animate_rig":
            break
    raise SystemExit(f"task failed: code {last.get('code')} {last.get('message', '')[:160]}")


def wait(task_id, minutes=20):
    end = time.time() + minutes * 60
    while time.time() < end:
        j = call("GET", f"/task/{task_id}")
        d = j.get("data", {})
        st = d.get("status")
        if st == "success":
            return d
        if st in ("failed", "cancelled", "banned", "expired", "unknown"):
            raise SystemExit(f"task {task_id} {st}")
        time.sleep(8)
    raise SystemExit(f"task {task_id} still running after {minutes} min")


def model_url(d):
    out = d.get("output", {}) or {}
    for k in ("pbr_model", "model", "base_model"):
        if out.get(k):
            return out[k]
    raise SystemExit("task has no model in its output")


def save(url, path):
    with urllib.request.urlopen(url, timeout=300) as r, open(path, "wb") as f:
        f.write(r.read())


def log(d, text):
    with open(os.path.join(d, "log.md"), "a", encoding="utf-8") as f:
        f.write(f"- {datetime.datetime.now():%Y-%m-%d %H:%M} {text}\n")


def finish(d, task_id, version, kind, label, data):
    name = f"{label}_tripo.glb" if label else "tripo.glb"
    save(model_url(data), os.path.join(d, name))
    log(d, f"Tripo hd {version} {kind}, account: tripo2 (API key), task {task_id}, credits {data.get('consumed_credit', '?')}")
    print("saved", os.path.join(d, name), "task", task_id)


def cmd_image(png, d, label=""):
    os.makedirs(d, exist_ok=True)
    tok = upload(png)
    task, v = submit(dict(type="image_to_model", file=dict(type=ftype(png), file_token=tok), **SETTINGS))
    finish(d, task, v, "single image", label, wait(task))


def cmd_multiview(d, front, left, back, right, label=""):
    os.makedirs(d, exist_ok=True)
    files = []
    for fp in (front, left, back, right):
        files.append(dict(type=ftype(fp), file_token=upload(fp)) if fp and fp != "-" else {})
    task, v = submit(dict(type="multiview_to_model", files=files, **SETTINGS))
    finish(d, task, v, "multiview", label, wait(task))


def cmd_rig(d, task_id, topology, label=""):
    task, _ = submit(dict(type="animate_rig", original_model_task_id=task_id, out_format="glb", rig_type=topology,
                          spec="tripo"))
    data = wait(task)
    name = f"{label}_rigged.glb" if label else "rigged.glb"
    save(model_url(data), os.path.join(d, name))
    log(d, f"Tripo rig {topology}, account: tripo2 (API key), task {task}")
    print("saved", os.path.join(d, name))


if __name__ == "__main__":
    cmd, args = sys.argv[1], sys.argv[2:]
    if cmd == "balance":
        print(balance() if key() else "no key")
    elif cmd == "can":
        ok = bool(key()) and balance() >= COST[args[0]]
        print("tripo2" if ok else "mcp")
        sys.exit(0 if ok else 1)
    elif cmd == "image":
        cmd_image(*args)
    elif cmd == "multiview":
        cmd_multiview(*args)
    elif cmd == "rig":
        cmd_rig(*args)
    else:
        raise SystemExit(__doc__)
