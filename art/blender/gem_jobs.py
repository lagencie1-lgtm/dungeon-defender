"""The table for art/blender/gem_seat.py: which gem every piece with torn glow gets. python art/blender/gem_jobs.py out.json [keys]"""
import json, os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
R, D, X = "round", "diamond", "hex"
GEMS = {
    "gear_amulet_hearthwatch": [dict(shape=X)], "gear_amulet_lanternwood": [dict(shape=X)], "gear_amulet_moonstone": [dict(shape=R)],
    "gear_amulet_riftkeeper": [dict(shape="drop")],
    "gear_boot_brambleguard": [dict(shape=D)], "gear_boot_moonstone": [dict(shape=X)], "gear_boot_riftkeeper": [dict(shape=R)],
    "gear_boot_rimewarden": [], "gear_boot_suncrest": [],
    "gear_bracer_brambleguard": [dict(shape=D)], "gear_bracer_cinderforge": [dict(shape=D)], "gear_bracer_hearthwatch": [dict(shape=D)],
    "gear_bracer_moonstone": [dict(shape=R)], "gear_bracer_riftkeeper": [dict(shape=D)],
    "gear_chestplate": [dict(shape=R)], "gear_chestplate_cinderforge": [dict(shape=R)], "gear_chestplate_riftkeeper": [dict(shape=R)],
    "gear_chestplate_suncrest": [dict(shape=R)],
    "gear_crown": [dict(shape=R, oval=1, near=i) for i in range(10)], "gear_crown_suncrest": [dict(shape=R)],
    "gear_cuisse_brambleguard": [dict(shape=R)], "gear_cuisse_cinderforge": [dict(shape=R)], "gear_cuisse_hearthwatch": [dict(shape=R)],
    "gear_cuisse_moonstone": [dict(shape=R)], "gear_cuisse_riftkeeper": [dict(shape=R)],
    "gear_goggles": [dict(shape=R, near=0, reach=0.2), dict(shape=R, near=1, reach=0.2)],
    "gear_greave_lanternwood": [dict(shape=X)], "gear_greave_moonstone": [dict(shape=R)], "gear_greave_riftkeeper": [dict(shape=R)],
    "gear_greave_rimewarden": [], "gear_hat_wizard": [dict(shape="star")],
    "gear_helm": [dict(shape=D, near=[0.5, 0.45], rx=0.05, rz=0.07)], "gear_helm_cinderforge": [dict(shape=D, near=1)], "gear_helm_hearthwatch": [dict(shape=D)],
    "gear_helm_riftkeeper": [dict(shape=D)],
    "gear_hood": [dict(shape=R, oval=1)], "gear_hood_lanternwood": [dict(shape=R)],
    "gear_mail": [dict(shape=R)], "gear_mail_hearthwatch": [dict(shape=R)], "gear_mail_moonstone": [dict(shape=R)], "gear_mail_rimewarden": [],
    "gear_pack": [dict(shape=R)], "gear_quiver": [],
    "gear_staff_brambleguard": [dict(shape="orb", c=[0.076, 0.017, 5.21], r=[0.285, 0.289, 0.394])],
    "gear_staff_riftkeeper": [dict(shape="orb", c=[0.026, -0.05, 5.26], r=[0.38, 0.385, 0.49])],
    "gear_staff_suncrest": [dict(shape="orb", c=[-0.008, 0, 4.864], r=[0.451, 0.44, 0.669])],
    "gear_crown_moonstone": [dict(shape=R, near=[0.5, 0.47], flat=1, reach=0.08)], "gear_crown_rimewarden": [dict(shape=D, near=[0.5, 0.3], flat=1)],
    "gear_hood_brambleguard": [dict(shape=D, near=[0.5, 0.89], flat=1)],
    "gear_tunic": [dict(shape=R)], "gear_tunic_brambleguard": [], "gear_tunic_lanternwood": [dict(shape=R, oval=1)],
}
TURNED = """gear_chestplate gear_chestplate_cinderforge gear_cuisse_brambleguard gear_cuisse_cinderforge gear_cuisse_hearthwatch gear_cuisse_moonstone gear_cuisse_riftkeeper gear_cuisse_rimewarden gear_helm gear_helm_cinderforge gear_helm_hearthwatch gear_helm_riftkeeper gear_mail gear_mail_hearthwatch gear_mail_moonstone gear_pack gear_tunic gear_tunic_brambleguard gear_tunic_lanternwood""".split()      # (their straightened or tapered mesh comes first)
EYE = {"gear_amulet_riftkeeper": [{"rx": 0.115, "rz": 0.165, "own": 1, "dx": 0.028, "dz": -0.047}],
       "gear_boot_riftkeeper": [{"tol": 0.1, "reach": 0.08, "rx": 0.055, "own": 1, "dx": 0.02, "dz": 0.004}],
       "gear_chestplate_riftkeeper": [{"tol": 0.1, "reach": 0.1}],
       "gear_cuisse_moonstone": [{"tol": 0.1}],
       "gear_cuisse_riftkeeper": [{"tol": 0.1, "reach": 0.1}],
       "gear_greave_moonstone": [{"tol": 0.1, "reach": 0.1}],
       "gear_greave_riftkeeper": [{"tol": 0.1, "reach": 0.1}],
       "gear_helm_riftkeeper": [{"tol": 0.1, "reach": 0.1}],
       "gear_mail_moonstone": [{"tol": 0.1, "reach": 0.1}],
       "gear_mail_hearthwatch": [{"own": 1, "dx": 0.017, "dz": -0.017, "rx": 0.07}],
       "gear_amulet_lanternwood": [{"high": 1.3, "grow": 1.08}],
       "gear_cuisse_brambleguard": [{"grow": 1.15}],
       "gear_greave_lanternwood": [{"grow": 1.25}],
       "gear_pack": [{"own": 1, "rx": 0.03, "dx": 0.018, "dz": -0.05}],
       "gear_crown": [{"grow": 1.12}, {"grow": 1.12}, {"grow": 1.12}, {"grow": 1.12}, {"grow": 1.12}, {"grow": 1.12}, {"grow": 1.12}, {"grow": 1.12}, {"grow": 1.12}, {"grow": 1.12}]}      # (set by eye on art/blender/gem_look.py pictures)
PAINT = {"gear_helm_cinderforge": "tripo_paint_1024.png", "gear_helm_riftkeeper": "tripo_paint_1024.png", "gear_crown_suncrest": "tripo_paint_1024.png"}
BALL = ["gear_crown_moonstone", "gear_crown_rimewarden", "gear_hood_brambleguard"]     # (their glow was a loose ball beside the gem: it goes)


def jobs(keys):
    src = json.load(open(os.path.join(ROOT, "tools", "audit", "sources.json")))
    fix = EYE
    out = []
    for k in keys:
        if k == "gear_helm_hearthwatch":
            live = "../dd-helm-fit/art/tripo/sets/Hearthwatch/helm/game/final.fbx"
        else:
            live = src[k][0]
        d = os.path.dirname(live)
        if live.startswith("art/redo/game"):
            whole, paint = "art/redo/%s.fbx" % k, "art/redo/%s_paint.jpg" % k
        else:
            whole = d + "/tripo.fbx"
            paint = d + "/" + PAINT.get(k, "final_paint.png")
            if not os.path.exists(os.path.join(ROOT, paint)): paint = d + "/tripo_paint_1024.png"
            fit = "../dd-helm-fit/%s/final_paint.png" % d          # (the paint that is live: back repainted in December)
            if os.path.exists(os.path.join(ROOT, fit)): paint = fit
            if k in BALL: paint = "art/cycles/%s_paint.png" % k
        turned = "art/cycles/%s.fbx" % k
        kept = "tools/redo/seat/%s_turned.fbx" % k                       # (the turned or tapered mesh before the gem)
        if k in TURNED and not os.path.exists(os.path.join(ROOT, kept)):
            import shutil; shutil.copy(os.path.join(ROOT, turned), os.path.join(ROOT, kept))
        gems = [dict(g, **(fix.get(k, [{}] * 20)[i] if i < len(fix.get(k, [])) else {})) for i, g in enumerate(GEMS[k])]
        out.append(dict(key=k, mesh=os.path.join(ROOT, kept if os.path.exists(os.path.join(ROOT, kept)) else live), live=os.path.join(ROOT, live), whole=os.path.join(ROOT, whole),
                        paint=os.path.join(ROOT, paint), out=os.path.join(ROOT, "tools", "redo", "seat", k + ".fbx"), gems=gems, ball=k in BALL))
    return out


if __name__ == "__main__":
    keys = sys.argv[2:] or list(GEMS)
    js = jobs(keys)
    json.dump(js, open(sys.argv[1], "w"), indent=1)
    print(len(js), "jobs")
