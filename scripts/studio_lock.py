"""The one Studio lock for this PC: tools/studio.lock in the MAIN checkout, shared by every git worktree.

(2026-11-29: each worktree used its own tools/studio.lock, so two threads' autotests ran at once and one run's
cleanup closed the other's Studio. 2026-12-03: found from git, not a fixed C:\\Projects path, so it still works
when the game folder moves to another PC or folder.)
"""
import os
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def path():
    try:
        common = subprocess.run(["git", "-C", ROOT, "rev-parse", "--path-format=absolute", "--git-common-dir"],
                                capture_output=True, text=True, check=True).stdout.strip()
        main = os.path.dirname(common)
    except (OSError, subprocess.CalledProcessError):
        main = ROOT
    os.makedirs(os.path.join(main, "tools"), exist_ok=True)
    return os.path.join(main, "tools", "studio.lock")
