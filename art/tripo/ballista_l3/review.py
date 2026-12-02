"""The tower review's own measures for one model (kit form: <name>.fbx + <name>_paint.png): match scores from the
painting's angle (scripts/tower_painterly.score -> match_score), 16-frame painted and grey turntables
(scripts/turntable16.py) and the phone-size stand-in (art/blender/phone_proxy.py, the run camera, 120 px tall).
Run: python art/tripo/ballista_l3/review.py <model.fbx> <label>   (writes into art/tripo/ballista_l3/<label>_*)"""
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import tower_painterly as TP  # noqa: E402

BLENDER = TP.BLENDER
PAINTING = os.path.join(ROOT, "art", "ref3d", "tower_ballista_l3.png")


def main():
    fbx, label = os.path.abspath(sys.argv[1]), sys.argv[2]
    out = lambda s: os.path.join(HERE, f"{label}_{s}")  # noqa: E731
    lines = TP.score(fbx, PAINTING, out("score.png"))
    print("\n".join(lines))
    open(out("score.txt"), "w", encoding="utf-8").write("\n".join(lines) + "\n")
    for px in (120, 360):
        subprocess.run([BLENDER, "-b", "-P", os.path.join(ROOT, "art", "blender", "phone_proxy.py"), "--", fbx,
                        out(f"phone{px}.png"), str(px)], capture_output=True)
    subprocess.run([sys.executable, os.path.join(ROOT, "scripts", "turntable16.py"), fbx, os.path.join(HERE, "work", label), "both"],
                   capture_output=True)
    for kind in ("paint", "grey"):
        t = os.path.join(HERE, "work", f"{label}_{kind}_turntable16.png")
        if os.path.exists(t):
            os.replace(t, out(f"turntable16_{kind}.png"))
    print("done", label)


if __name__ == "__main__":
    main()
