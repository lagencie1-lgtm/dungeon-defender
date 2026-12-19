"""Blind picture judge for towers (coordinator 2026-11-26: Codex judges still pictures, Gemini only video): the same
phone view before and after a change, A and B in an order set by a coin flip, with the painting for reference; Codex
is not told which is new. The Codex call is the one from scripts/tree_judge.py (claude/project-thread-le4t28).
  python scripts/tower_judge.py <painting.png> <before.png> <after.png> "<what the tower is>" [out.md]
  (the judge is gpt-6.3-astra since 2026-12-19, Lemp: graphical checks on Astra 6.3; older scores came from gpt-6.1-terra;
  JUDGE_MODEL=<id> picks another one)
Prints the verdict and which picture was which; appends both to out.md (default reviews/towers/judge.md)."""
import glob
import json
import os
import random
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

PROMPT = """You are a harsh, independent art director for stylised fantasy games (Kingdom Rush, hand-painted Roblox
games). Picture 1 is the concept painting of a tower defence tower: {what}. Pictures 2 and 3, labelled A and B, are
in-game phone screenshots of the same view with that tower built. Look only at the TOWER, not the UI, path or enemies.
For A and for B score 1-10: reads as the painted tower at phone size; whole tower visible and well framed; shape and
proportions true to the painting; colours and materials. Then say which is better overall (A or B), and the 3 biggest
remaining flaws of the better one, each with a concrete fix. Plain English, under 250 words."""


def codex(prompt, images, model=None, cwd=None, sandbox="read-only"):
    """model: one Codex model id for this call (2026-11-29: "gpt-6.2-astra" as a second judge and art helper), else
    the judge's own model with fallbacks; cwd and sandbox let a helper edit files in a scratch folder"""
    pattern = os.path.join(os.path.expanduser("~"), ".vscode", "extensions", "openai.chatgpt-*", "bin", "windows-x86_64", "codex.exe")
    exe = sorted(glob.glob(pattern))[-1]
    listed = [m["slug"] for m in json.load(open(os.path.expanduser("~/.codex/models_cache.json"), encoding="utf-8")).get("models", [])]
    models = [model] if model else ["gpt-6.3-astra", "gpt-6.1-terra"] + [m for m in listed if m.startswith("gpt-") and "reserve" not in m and m not in ("gpt-6.3-astra", "gpt-6.1-terra")]
    # (2026-11-29: one answer file per call; four judges run at once shared one file and swapped answers)
    out = os.path.join(tempfile.gettempdir(), f"tower_judge_answer_{os.getpid()}_{random.randrange(10**9)}.txt")
    last = ""
    for model in models:
        if os.path.exists(out):
            os.remove(out)
        args = [exe, "exec", "-m", model, "--skip-git-repo-check", "--sandbox", sandbox, "--ephemeral", "-o", out]
        if cwd:
            args += ["-C", cwd]
        for path in images:
            args += ["-i", os.path.abspath(path)]
        run = subprocess.run(args, input=prompt, capture_output=True, text=True, encoding="utf-8", errors="ignore", timeout=1800)
        if os.path.exists(out) and open(out, encoding="utf-8").read().strip():
            text = open(out, encoding="utf-8").read()
            os.remove(out)
            return "codex " + model, text
        last = (run.stderr or run.stdout)[-400:]
    raise RuntimeError("Codex gave no answer: " + last)


def main():
    painting, before, after, what = sys.argv[1:5]
    out = sys.argv[5] if len(sys.argv) > 5 else os.path.join(ROOT, "reviews", "towers", "judge.md")
    flip = random.random() < 0.5
    a, b = (after, before) if flip else (before, after)
    who, verdict = codex(PROMPT.format(what=what), [painting, a, b], model=os.environ.get("JUDGE_MODEL"))
    key = f"A = {'after' if flip else 'before'}, B = {'before' if flip else 'after'}"
    text = f"## {what}\n{who}; {key}\n\n{verdict.strip()}\n"
    print(text)
    with open(out, "a", encoding="utf-8") as f:
        f.write(text + "\n")


if __name__ == "__main__":
    main()
