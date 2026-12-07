"""Four views of the Ballista level 3 painting for Tripo's multiview-to-3D (2026-12-01 test): one 2x2 sheet painted by
Codex from art/ref3d/tower_ballista_l3.png, so the views stay consistent, then cropped to front/right/back/left.
Run: python art/tripo/ballista_l3/make_views.py [extra note for a repaint]"""
import glob
import os
import shutil
import subprocess
import sys
import time

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
PAINTING = os.path.join(ROOT, "art", "ref3d", "tower_ballista_l3.png")
MODELS = [os.environ.get("CODEX_MODEL", "gpt-6.2-sol")]   # (same as pipeline.py: Sol 6.2, medium effort)
EFFORT = os.environ.get("CODEX_EFFORT", "medium")

PROMPT = """The attached picture is the concept painting of a tower for a friendly hand-painted fantasy tower defence
game: a round stone bastion with a dark wooden top ring, three crimson banners with cream borders and a gold leaf
emblem hanging from brass rods, grass tufts at the foot, and on top two big wooden crossbows (ballistae) side by side
on brass mounts, each with a dark iron bow, a cream string, a steel bolt with red fletching and brass fittings.

Use your image generation tool to paint ONE square image, a 2x2 grid of four equal square panels, showing this exact
same tower from four sides for a 3D modeller: top-left FRONT (as in the painting, but straight on), top-right RIGHT
side (turned 90 degrees), bottom-left BACK, bottom-right LEFT side. Rules for every panel:
- the same hand-painted painterly style, colours and materials as the painting; it must be the same object
- orthographic-looking, camera at mid height of the tower, looking level, no perspective tilt
- the whole tower in frame with a margin, same scale and same ground line (the base sits at the same height) in all
  four panels
- plain flat light-grey background (#D8D8D8), no cast shadow, no ground plane, no grass mat, no props, no text, no
  labels, no panel borders
- both crossbows point forward (toward the FRONT viewer) in every view; keep them chunky and clearly separated from
  each other, with thick bows and visible gaps, never merged into thin lines
- the banners: one in the middle of the front and one on each front side, as in the painting; the back has no banner
  unless you can see one wrapping round
{extra}
Save the image as views_sheet.png in the current folder. Reply only with the file path."""


def codex_exe():
    pattern = os.path.expandvars(r"%USERPROFILE%\.vscode\extensions\openai.chatgpt-*\bin\windows-x86_64\codex.exe")
    return sorted(glob.glob(pattern))[-1]


def main():
    extra = " ".join(sys.argv[1:])
    target = os.path.join(HERE, "views_sheet.png")
    exe = codex_exe()
    for model in MODELS:
        started = time.time()
        r = subprocess.run([exe, "exec", "-m", model, "-c", f"model_reasoning_effort={EFFORT}", "--skip-git-repo-check", "--sandbox", "workspace-write", "-i", PAINTING,
                            "-"], input=PROMPT.format(extra=("- " + extra) if extra else ""), cwd=HERE, capture_output=True,
                           text=True, encoding="utf-8", errors="ignore", timeout=1500)
        if not os.path.exists(target) or os.path.getmtime(target) < started:
            made = [p for p in glob.glob(os.path.expanduser("~/.codex/generated_images/*/*.png")) if os.path.getmtime(p) > started]
            if made:
                shutil.copy(max(made, key=os.path.getmtime), target)
        if os.path.exists(target) and os.path.getmtime(target) >= started:
            print("made with", model)
            break
        print(model, "gave nothing:", (r.stderr or r.stdout)[-600:])
    else:
        raise SystemExit("no sheet")
    im = Image.open(target).convert("RGB")
    w, h = im.size
    for name, (cx, cy) in {"front": (0, 0), "right": (1, 0), "back": (0, 1), "left": (1, 1)}.items():
        im.crop((cx * w // 2, cy * h // 2, (cx + 1) * w // 2, (cy + 1) * h // 2)).save(os.path.join(HERE, f"view_{name}.png"))
    print("cropped", im.size)


if __name__ == "__main__":
    main()
