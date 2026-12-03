"""Render the original companion foley, its Roblox cue map and a local listening page.

Run with Python, NumPy and SciPy. Each half-second slot has silence on both sides
so seeking in the compressed Roblox copy cannot cut into the next sound.
"""
import json
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

HERE = Path(__file__).resolve().parent
RATE = 44100
SLOT = 0.5
T = np.arange(int(RATE * 0.40)) / RATE


def tap(hz, decay, glide=0, attack=.003):
    # Exponentially falling pitch, with the phase obtained by integration.
    phase = 2 * np.pi * (hz * T + glide * decay * (1 - np.exp(-T / decay)))
    return np.sin(phase) * (1 - np.exp(-T / attack)) * np.exp(-T / decay)


def brush(rng, low, high, decay, attack=.008, flutter=0):
    band = butter(2, [low, high], fs=RATE, btype="bandpass", output="sos")
    noise = sosfilt(band, rng.normal(size=T.size))
    ripple = 1 - .65 * np.sin(np.pi * flutter * T) ** 2
    return noise / np.std(noise) * ripple * (1 - np.exp(-T / attack)) * np.exp(-T / decay)


def after(sound, delay):
    samples = round(delay * RATE)
    return np.pad(sound, (samples, 0))[:T.size]


# Each instrument describes the contact material or displaced air of one gait.
# f varies the tuning of each take without shifting its contact rhythm.
def jelly(r, f):
    return tap(230*f, .033, 520) + .55*after(tap(430*f, .021, -210), .036)


def leaves(r, f):
    return .65*brush(r, 780, 3100, .025) + after(brush(r, 1200, 4200, .018), .030*f) + tap(360*f, .013)


def pebbles(r, f):
    return tap(355*f, .024, 150) + .62*after(tap(940*f, .012), .013) + .35*after(tap(676*f, .018), .031*f)


def velvet(r, f):
    return tap(310*f, .023, 60, .007) + .32*brush(r, 450, 1500, .025) + .38*after(tap(280*f, .013), .027)


def cinders(r, f):
    return tap(350*f, .020, 130) + .5*brush(r, 850, 2600, .018) + .5*after(tap(1430*f, .007, -300), .029)


def granite(r, f):
    return tap(147*f, .048, 65) + .65*tap(342*f, .028) + .55*after(brush(r, 480, 1900, .035), .014)


def scales(r, f):
    return tap(246*f, .035, 155) + .47*after(brush(r, 650, 2550, .028, flutter=58), .022)


def hoof(r, f):
    return tap(710*f, .022, 170) + .52*tap(1140*f, .012) + .55*after(tap(482*f, .022), .046*f)


def hollow(r, f):
    return tap(185*f, .055, -70) + .6*tap(382*f, .043, -110) + .35*brush(r, 360, 1220, .048, .019)


def wing(r, f):
    return brush(r, 320, 1650, .049, .036) + .4*after(brush(r, 820, 2350, .027), .056*f)


def sunwing(r, f):
    return brush(r, 460, 1950, .058, .031) + .38*after(cinders(r, f*1.24), .062)


def wingbuzz(r, f):
    pulse = .4 + .6*np.sin(np.pi*60*T)**2
    return pulse*(tap(342*f, .067, -55, .017) + .48*tap(684*f, .059, -110, .015)) + .23*brush(r, 650, 1600, .045)


# Order is also the order of the listening reel, from common through mythic.
PETS = [
    ("Slimey", "Slimey", jelly, "dig"), ("Leafling", "Leafling", leaves, "pounce"),
    ("Stonepup", "Stonepup", pebbles, "rally"), ("MossKitten", "Moss Kitten", velvet, "mark"),
    ("Glowbug", "Glowbug", wingbuzz, "mark"), ("EmberFox", "Ember Fox", cinders, "spark"),
    ("CrystalOwl", "Crystal Owl", wing, "rally"), ("MiniGolem", "Mini Golem", granite, "rally"),
    ("BabyDragon", "Baby Dragon", scales, "pounce"), ("StarUnicorn", "Star Unicorn", hoof, "dig"),
    ("Phoenix", "Sunfire Phoenix", sunwing, "pounce"), ("VoidDrake", "Void Drake", hollow, "rally"),
]


def peak(signal):
    return signal / np.max(np.abs(signal))


def move_motif(name):
    with wave.open(str(HERE / f"pet_{name}.wav"), "rb") as wav:
        assert (wav.getframerate(), wav.getnchannels(), wav.getsampwidth()) == (RATE, 1, 2)
        data = np.frombuffer(wav.readframes(wav.getnframes()), dtype="<i2").astype(float)
    return peak(np.pad(data, (0, max(0, T.size - data.size)))[:T.size])


def slot(signal, level):
    signal -= signal.mean()
    signal *= np.clip(T/.002, 0, 1) * np.clip((T[-1]-T)/.015, 0, 1)
    signal = np.round(peak(signal) * level * 32767).astype("<i2")
    lead = round(.025 * RATE)
    return np.pad(signal, (lead, round(SLOT * RATE) - signal.size - lead))


def listening_page():
    cards = []
    for kind, name, _, move in PETS:
        labels = ["Wing A", "Wing B"] if kind in {"Glowbug", "CrystalOwl", "Phoenix"} else ["Step A", "Step B"]
        buttons = []
        for i, label in enumerate([*labels, move.title(), "Pickup"]):
            file_name = clip_name(kind, i)
            buttons.append(f'<button data-file="{file_name}" aria-label="{name}, {label}">{label}</button>')
        cards.append(f'<section><img src="../icons/pet_{kind.lower()}.png" alt=""><h2>{name}</h2>'
                     f'<div>{"".join(buttons)}</div></section>')
    html = """<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1"><title>Realm Guardians · Pet sounds</title>
<style>
*{box-sizing:border-box}body{margin:0 auto;max-width:1000px;padding:24px;background:#32251c;color:#f3e6c8;font:16px system-ui}
h1,h2{font-family:Georgia,serif}main{display:grid;gap:12px;grid-template-columns:repeat(auto-fit,minmax(min(100%,270px),1fr))}
section{background:#46301e;border:1px solid #8c693d;border-radius:10px;padding:14px}
img{width:60px;height:60px;object-fit:contain;vertical-align:middle}h2{display:inline-block;margin:0 8px;vertical-align:middle}
section div{display:flex;gap:4px;margin-top:10px}button{flex:1;min-height:44px;color:#382719;background:#f3e6c8;border:0;border-radius:5px;cursor:pointer}
button:focus-visible{outline:3px solid #eab85b;outline-offset:1px}button:active{background:#d6aa50}
</style><h1>Realm Guardians · Pet sounds</h1><main>CARDS</main><p role="status"></p>
<script>
const player = new Audio();
document.querySelector('main').addEventListener('click', event => {
  const button = event.target.closest('button');
  if (!button) return;
  player.src = 'companions/' + button.dataset.file;
  player.play().catch(error => {
    if (error.name !== 'AbortError') document.querySelector('[role=status]').textContent = 'Could not play the sound file.';
  });
});
</script></html>
"""
    (HERE / "listen.html").write_text(html.replace("CARDS", "\n".join(cards)), encoding="utf-8")


def clip_name(kind, index):
    return f"{kind}_{('movement_a', 'movement_b', 'ability', 'pickup')[index]}.wav"


def write_wav(path, samples):
    with wave.open(str(path), "wb") as wav:
        wav.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        wav.writeframes(samples.tobytes())


def render():
    clips, starts = [], {}
    singles = HERE / "companions"
    singles.mkdir(exist_ok=True)
    for index, (kind, _, instrument, move) in enumerate(PETS):
        rng = np.random.default_rng(611 + index)
        starts[kind] = len(clips) * SLOT
        clips.append(slot(instrument(rng, 1), .43))
        clips.append(slot(instrument(rng, .90), .38))
        gesture = peak(instrument(rng, .80))
        clips.append(slot(.85*gesture + after(.80*move_motif(move), .035), .75))
        # A B5–E6 dyad on muted brass makes every successful grab recognizable.
        brass = tap(987.77, .041) + .18*tap(2380, .015)
        answer = tap(1318.51, .058) + .14*tap(3140, .018)
        clips.append(slot(.95*peak(instrument(rng, 1.15)) + after(.64*brass, .027) + after(.76*answer, .093), .68))
        for i, clip in enumerate(clips[-4:]):
            write_wav(singles / clip_name(kind, i), clip)
    write_wav(HERE / "pet_companions.wav", np.concatenate(clips))
    manifest = {"slot": SLOT, "starts": starts}
    (HERE.parents[1] / "src/shared/PetSoundRegions.json").write_text(json.dumps(manifest, indent=2) + "\n")
    listening_page()


if __name__ == "__main__":
    render()
