"""Before | now side by side for the phone: the game camera in real time, then at quarter speed, then the 3/4 view.

    python scripts/before_after.py <before capture dir> <now capture dir> <out.mp4>
"""
import glob
import os
import re
import shutil
import subprocess
import sys
import tempfile

MAIN = r"C:\Projekte\dungeon-defender"
FFMPEG = (glob.glob(os.path.join(MAIN, "tools", "ffmpeg", "*", "bin", "ffmpeg.exe"))
          + glob.glob(os.path.join(MAIN, "tools", "ffmpeg", "bin", "ffmpeg.exe")) + [shutil.which("ffmpeg") or "ffmpeg"])[0]


def segment(before, now, out):
    # both films at the same height, side by side, the shorter one holding its last frame
    f = ("[0:v]scale=-2:540,setsar=1,tpad=stop_mode=clone:stop_duration=30[a];"
         "[1:v]scale=-2:540,setsar=1,tpad=stop_mode=clone:stop_duration=30[b];"
         "[a][b]hstack=shortest=1,scale=1280:-2,pad=1280:720:(ow-iw)/2:(oh-ih)/2,fps=30[v]")
    dur = max(probe(before), probe(now))
    subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-i", before, "-i", now, "-filter_complex", f, "-map", "[v]",
                    "-t", "%.2f" % dur, "-c:v", "libx264", "-pix_fmt", "yuv420p", out], check=True)


def probe(path):
    # (only ffmpeg.exe is in tools/: the length is read from its file summary)
    err = subprocess.run([FFMPEG, "-i", path], capture_output=True, text=True).stderr
    h, m, sec = re.search(r"Duration: (\d+):(\d+):([\d.]+)", err).groups()
    return int(h) * 3600 + int(m) * 60 + float(sec)


def main(before, now, out):
    tmp = tempfile.mkdtemp()
    parts = []
    for name in ("combo_game.mp4", "combo_game_slow.mp4", "combo_front.mp4"):
        p = os.path.join(tmp, name)
        segment(os.path.join(before, name), os.path.join(now, name), p)
        parts.append(p)
    lst = os.path.join(tmp, "list.txt")
    with open(lst, "w") as f:
        f.writelines("file '%s'\n" % p.replace("\\", "/") for p in parts)
    subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", out],
                   check=True)
    print("wrote", out, "%.1f s" % probe(out))


if __name__ == "__main__":
    main(*sys.argv[1:4])
