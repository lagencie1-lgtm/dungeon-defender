"""The game's sound effects: free CC0 recordings (art/sounds/sfx/src, see SOURCES.md), cut and mixed for phones.

Why (Lemp 2026-12-17: "the sounds are still extremely bad in the whole game"): every sound used Roblox's built-in
engine files (oof, jump, the volume slider tick), so goblins said "oof" and coins were a slider click. Each slot
now has up to three CC0 candidates. The first one is the pick; Lemp can switch any slot in the listening room.

  python art/sounds/sfx.py           -> art/sounds/sfx/out/<Slot>_<n>.ogg (every candidate), sfx/out/report.json
                                        and art/sounds/<slot>.ogg (the picked one of each slot, what gets uploaded)
  python art/sounds/sfx.py --check   only measure the picked files against the rules below (exit 1 on a break)
  python art/sounds/sfx.py "Sound picks: Click 1, Coin 2, ..."   the line the listening room copies: saves it as
                                        sfx/picks.json ("none" = keep option 1 for now, list it as needing a new
                                        sound) and builds again

Rules (6A, audio section; the agent cannot hear, so everything is measured):
  - starts at once: the first loud sample (10% of peak) within 15 ms of the file's start
  - short: a UI sound <= 0.35 s, a combat sound <= 0.9 s, a boss or jingle <= 2.2 s, faded out at the end
    (nothing rings after the core sound)
  - heard on a phone: at most 35% of the energy under 120 Hz (phones play nothing down there); a 90 Hz high-pass
  - even loudness: every file is set to the same level (RMS of its loud part), peaks under -1 dBFS; the mix
    between sounds is Config.Sounds Volume, not the files
Upload the picked files with: python scripts/upload_sounds.py (ids go into Config.Sounds).
"""
import json
import os
import subprocess
import sys

import numpy as np

RATE = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "sfx", "src")
OUT = os.path.join(HERE, "sfx", "out")
PICKS = os.path.join(HERE, "sfx", "picks.json")  # { Slot: candidate number (1-based) }, written from the listening room

MAX_LEN = {"ui": 0.35, "combat": 0.9, "big": 2.2}
TARGET_RMS = -18.0  # dBFS over the loud part
PEAK = -1.0  # dBFS
LOW_MAX = 0.35

# Slot -> (kind, what it is, [candidates]); a candidate is (source file in sfx/src, options)
# options: start/length (seconds, cut from the source), pitch (playback rate baked in), layer (second file mixed in,
# with layer_gain in dB), gain (dB, before the level match)
SLOTS = {
    # ---- buttons and rewards (played on this device only, Ui.playSound)
    "Click": ("ui", "a button tap", [
        ("kenney-interface__select_002.ogg", {}),
        ("kenney-ui__click1.ogg", {}),
        ("artisticdude-rpg__interface1.ogg", {}),
    ]),
    "Coin": ("ui", "coins or mana counted, a reward claimed", [
        ("rubberduck-rpg__item_coins_01.ogg", {}),
        ("rubberduck-rpg__item_coins_03.ogg", {"length": 0.35}),
        ("kenney-rpg__handleCoins2.ogg", {}),
    ]),
    "Sell": ("combat", "a defender sold (a handful of coins)", [
        ("kenney-rpg__handleCoins.ogg", {"length": 0.6}),
        ("rubberduck-rpg__item_coins_02.ogg", {"length": 0.55}),
        ("wobbleboxx-levelup__Coin01.ogg", {"length": 0.7}),
    ]),
    "Upgrade": ("combat", "a defender upgraded (a rising chime)", [
        ("wobbleboxx-levelup__Rise02.ogg", {"length": 0.65}),
        ("kenney-interface__confirmation_002.ogg", {}),
        ("kenney-interface__maximize_006.ogg", {}),
    ]),
    # ---- the fight (played at a spot in the world)
    "Swing": ("combat", "the hero's sword swing", [
        ("artisticdude-rpg__swing2.ogg", {}),
        ("ogrebane-battle__swish_3.ogg", {}),
        ("burnes-wooshes__Swish_1.ogg", {}),
    ]),
    "Build": ("combat", "a defender placed, a wall rebuilt (wood knocked in)", [
        ("rubberduck-woodmetal__wood_hammer_01.ogg", {}),
        ("kenney-impact__impact_plank_medium_000.ogg", {"length": 0.4}),
        ("kenney-rpg__chop.ogg", {}),
    ]),
    "Land": ("combat", "a heavy landing (hero leap, boss stomp, a wall breaking)", [
        ("rubberduck-hit__bfh1_hit_02.ogg", {"length": 0.6}),
        ("rubberduck-woodmetal__wood_hammer_02.ogg", {"pitch": 0.7}),
        ("kenney-impact__impact_punch_heavy_000.ogg", {"layer": "rubberduck-woodmetal__wood_hammer_02.ogg", "layer_gain": -4}),
    ]),
    "Explosion": ("combat", "a fireball or a boss slam landing", [
        ("rubberduck-bang__bang_09.ogg", {"length": 0.8}),
        ("rubberduck-bang__bang_06.ogg", {"length": 0.8}),
        ("rubberduck-bang__cannon_02.ogg", {"length": 0.9}),
    ]),
    "CannonShot": ("combat", "the Flame Cannon lets its fireball go", [
        ("rubberduck-rpg__spell_fire_07.ogg", {}),
        ("rubberduck-rpg__spell_fire_06.ogg", {"length": 0.6}),
        ("rubberduck-bang__cannon_04.ogg", {"length": 0.5, "gain": -6}),
    ]),
    "ArrowShot": ("combat", "a Ranger archer looses an arrow", [
        ("ogrebane-battle__Bow.ogg", {}),
        ("burnes-wooshes__Swish_4.ogg", {}),
        ("burnes-wooshes__Whistle_1.ogg", {"length": 0.45}),
    ]),
    "BallistaShot": ("combat", "the Ballista fires its bolt (a deep twang and a wooden thunk)", [
        ("ogrebane-battle__Bow.ogg", {"pitch": 0.7, "layer": "kenney-impact__impact_wood_heavy_000.ogg", "layer_gain": -3}),
        ("burnes-wooshes__Thunk_1.ogg", {}),
        ("rubberduck-woodmetal__wood_slam_01.ogg", {"length": 0.5}),
    ]),
    "Frost": ("combat", "the Frost Crystal's ice wave", [
        ("rubberduck-hit__bfh1_glass_hit_01.ogg", {}),
        ("kenney-impact__impact_glass_light_000.ogg", {"pitch": 1.2}),
        ("rubberduck-rpg__spell_02.ogg", {}),
    ]),
    "Zap": ("combat", "the Storm Obelisk's lightning", [
        ("kenney-digital__zap1.ogg", {"length": 0.45}),
        ("rubberduck-sfx2__sfx100v2_thunder_01.ogg", {"start": 0.7, "length": 0.8}),
        ("kenney-scifi__forceField_000.ogg", {"length": 0.5}),
    ]),
    "PortalHit": ("big", "a goblin reaches the portal (a warning bell)", [
        ("kenney-impact__impact_bell_heavy_000.ogg", {"length": 1.0}),
        ("rubberduck-sfx__gong_02.ogg", {"length": 1.0}),
        ("rubberduck-hit__bfh1_glass_hit_02.ogg", {}),
    ]),
    "GoblinDie": ("combat", "a goblin is defeated (short, they die all the time)", [
        ("rubberduck-creature2__die_02.ogg", {"length": 0.45}),
        ("rubberduck-creature__hurt_02.ogg", {"length": 0.4}),
        ("rubberduck-creature__cute_01.ogg", {}),
    ]),
    "BossRoar": ("big", "a boss walks in", [
        ("rubberduck-rpg__creature_roar_03.ogg", {}),
        ("rubberduck-creature2__roar_06.ogg", {}),
        ("rubberduck-rpg__creature_roar_02.ogg", {}),
    ]),
    "BossDie": ("big", "a boss is defeated", [
        ("rubberduck-creature2__roar_04.ogg", {"pitch": 0.8}),
        ("rubberduck-creature__troll_02.ogg", {"pitch": 0.85}),
        ("rubberduck-rpg__creature_roar_02.ogg", {"pitch": 0.75}),
    ]),
    "Sneak": ("ui", "a sneaky goblin's quick feet", [
        ("kenney-rpg__footstep01.ogg", {"pitch": 1.3}),
        ("kenney-impact__footstep_grass_001.ogg", {"length": 0.2}),
        ("kenney-rpg__footstep00.ogg", {"pitch": 1.3}),
    ]),
    # ---- the run's big moments (played on this device only)
    "WaveStart": ("big", "a wave starts (drums)", [
        ("kenney-jingles__jingles_HIT10.ogg", {}),
        ("kenney-jingles__jingles_HIT03.ogg", {}),
        ("kenney-jingles__jingles_STEEL10.ogg", {}),
    ]),
    "Victory": ("big", "the map is won", [
        ("kenney-jingles__jingles_PIZZI02.ogg", {}),
        ("kenney-jingles__jingles_STEEL09.ogg", {}),
        ("kenney-jingles__jingles_SAX02.ogg", {}),
    ]),
    "Defeat": ("big", "the portal falls", [
        ("kenney-jingles__jingles_PIZZI01.ogg", {}),
        ("kenney-jingles__jingles_STEEL01.ogg", {}),
        ("kenney-jingles__jingles_SAX01.ogg", {}),
    ]),
}


def decode(path, start=0.0, length=None, pitch=1.0):
    chain = []
    if pitch != 1.0:
        chain.append(f"asetrate={int(RATE * pitch)},aresample={RATE}")
    chain.append("highpass=f=90")
    cmd = ["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(RATE), "-af", ",".join(chain), "-f", "f32le", "-"]
    x = np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, np.float32).astype(np.float64)
    a = int(start * RATE)
    x = x[a:]
    return x


def onset(x):
    a = np.abs(x)
    return int(np.argmax(a > a.max() * 0.1)) if len(x) else 0


def build(kind, source, opts):
    x = decode(os.path.join(SRC, source), opts.get("start", 0.0), None, opts.get("pitch", 1.0))
    x = x[max(0, onset(x) - int(0.003 * RATE)):]
    if "layer" in opts:
        y = decode(os.path.join(SRC, opts["layer"]))
        y = y[max(0, onset(y) - int(0.003 * RATE)):] * 10 ** (opts.get("layer_gain", 0) / 20)
        y = y / (np.abs(y).max() or 1) * np.abs(x).max() * 10 ** (opts.get("layer_gain", 0) / 20)
        n = max(len(x), len(y))
        x = np.pad(x, (0, n - len(x))) + np.pad(y, (0, n - len(y)))
    # end: where it falls under 1% of its peak for good, capped by the slot length
    a = np.abs(x)
    loud = np.where(a > a.max() * 0.01)[0]
    end = (loud[-1] + 1) if len(loud) else len(x)
    end = min(end, int(min(opts.get("length", 99), MAX_LEN[kind]) * RATE))
    x = x[:end].copy()
    fade = min(len(x) // 3, int((0.12 if kind == "big" else 0.04) * RATE))
    if fade > 0:
        x[-fade:] *= np.linspace(1, 0, fade) ** 2
    x *= 10 ** (opts.get("gain", 0) / 20)
    # level match: RMS of the loud part to TARGET_RMS, peaks held under PEAK (a soft limiter, never a hard clip)
    loud = x[np.abs(x) > np.abs(x).max() * 0.05]
    rms = np.sqrt(np.mean(loud ** 2)) if len(loud) else 1e-9
    x *= 10 ** (TARGET_RMS / 20) / rms
    ceiling = 10 ** (PEAK / 20)
    over = np.abs(x) > ceiling * 0.8
    if over.any():
        knee = ceiling * 0.8
        s = np.sign(x)
        m = np.abs(x)
        m[over] = knee + (ceiling - knee) * np.tanh((m[over] - knee) / (ceiling - knee))
        x = s * m
    return x


def measure(x):
    a = np.abs(x)
    spec = np.abs(np.fft.rfft(x * np.hanning(len(x)))) ** 2
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    loud = x[a > a.max() * 0.05]
    return {
        "seconds": round(len(x) / RATE, 3),
        "onset_ms": round(onset(x) / RATE * 1000, 1),
        "peak_db": round(20 * np.log10(a.max() + 1e-12), 1),
        "rms_db": round(20 * np.log10(np.sqrt(np.mean(loud ** 2)) + 1e-12), 1),
        "low_share": round(float(spec[f < 120].sum() / spec.sum()), 3),
        "centre_hz": int((spec * f).sum() / spec.sum()),
    }


def problems(kind, m):
    bad = []
    if m["onset_ms"] > 15:
        bad.append(f"starts {m['onset_ms']} ms late")
    if m["seconds"] > MAX_LEN[kind] + 0.01:
        bad.append(f"{m['seconds']} s long")
    if m["low_share"] > LOW_MAX:
        bad.append(f"{int(m['low_share'] * 100)}% under 120 Hz")
    if m["peak_db"] > PEAK + 0.05:
        bad.append(f"peak {m['peak_db']} dB")
    return bad


def write_ogg(x, path):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "7", "-serial_offset", "1", "-fflags", "+bitexact", "-flags:a", "+bitexact", path], input=x.astype(np.float32).tobytes(), check=True)


def snake(name):
    return "".join("_" + c.lower() if c.isupper() and i else c.lower() for i, c in enumerate(name))


def save_picks(line):
    picks, none = {}, []
    for part in line.split(":", 1)[-1].split(","):
        slot, _, n = part.strip().partition(" ")
        if slot in SLOTS:
            if n.strip() == "none":
                none.append(slot)
            else:
                picks[slot] = int(n)
    json.dump({**picks, "_needs_new": none}, open(PICKS, "w"), indent=1)
    print("needs a new sound:", ", ".join(none) or "nothing")


def main():
    pasted = [a for a in sys.argv[1:] if not a.startswith("--")]
    if pasted:
        save_picks(" ".join(pasted))
    picks = json.load(open(PICKS)) if os.path.exists(PICKS) else {}
    picks.pop("_needs_new", None)
    check_only = "--check" in sys.argv
    os.makedirs(OUT, exist_ok=True)
    report, broken = {}, 0
    for slot, (kind, what, candidates) in SLOTS.items():
        pick = int(picks.get(slot, 1))
        report[slot] = {"kind": kind, "what": what, "pick": pick, "candidates": []}
        for n, (source, opts) in enumerate(candidates, 1):
            if check_only and n != pick:
                continue
            x = build(kind, source, opts)
            m = measure(x)
            bad = problems(kind, m)
            report[slot]["candidates"].append({"n": n, "source": source, "opts": opts, "file": f"{slot}_{n}.ogg", **m,
                                               "problems": bad})
            if n == pick:
                broken += len(bad)
                print(f"{slot:12} pick {n}: {m['seconds']:.2f}s low {int(m['low_share'] * 100):2}% "
                      f"centre {m['centre_hz']:5} Hz  {source}  {'; '.join(bad) or 'ok'}")
            if not check_only:
                write_ogg(x, os.path.join(OUT, f"{slot}_{n}.ogg"))
                if n == pick:
                    write_ogg(x, os.path.join(HERE, snake(slot) + ".ogg"))
    if not check_only:
        json.dump(report, open(os.path.join(OUT, "report.json"), "w"), indent=1)
    print(f"{broken} rule breaks in the picked sounds")
    sys.exit(1 if broken else 0)


if __name__ == "__main__":
    main()
