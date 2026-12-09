"""Map beauty round 5 (Lemp 2026-12-09: "roads and forest go"): new ground paintings for the battle maps.

  python scripts/ground_paint.py [name ...]        paint the missing ones (Codex gpt-6.2-sol, medium)
  python scripts/ground_paint.py maps [name ...]   make the normal and roughness maps from each painting

Each painting is a seamless square terrain tile in the art set's style (art/STYLE.md), painted with the old
painting and the map's target picture as references. Writes art/textures/<name>.png, and with `maps`
<name>_n.png (normal, from the painting's brightness as height) and <name>_r.png (roughness).
"""
import os
import sys
import time

from PIL import Image, ImageFilter, ImageOps
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, "art", "textures")
BEAUTY = os.path.join(ROOT, "reviews", "maps", "beauty")
sys.path.insert(0, os.path.join(ROOT, "scripts"))
os.environ.setdefault("CODEX_MODEL", "gpt-6.2-sol")
os.environ.setdefault("CODEX_EFFORT", "medium")

STYLE = ("Seamless tileable hand-painted stylized game terrain texture, seen straight from above, filling the whole "
         "square. Friendly painted fantasy style for a kids' tower defence game: chunky readable shapes, soft "
         "painterly brush strokes, gentle light from the top-left baked into each shape, soft dark lines between "
         "pieces, no perspective, no lighting gradient or vignette across the image, no text, no border. The left "
         "edge must continue seamlessly into the right edge and the top into the bottom. Calm and low in detail: "
         "it is repeated across a big floor and seen small on a phone, so no single eye-catching feature, even "
         "value across the tile. ")

PAINTINGS = {
    # Magma: the road must be a light, cool step above the dark basalt floor and the lava (judge: "paint the lane a
    # lighter, cooler ash tone over dark basalt")
    "t_road_ash": ("MagmaFortress", "t_cobble",
                   "A volcanic fortress road: broad, worn, flat-topped paving stones of mixed sizes in a LIGHT cool "
                   "ash grey (#9C9A9E to #D2D0D2, a faint blue-violet cast in the shade), fine pale ash dust in the "
                   "joints (joints #6E6A70, never black), a few cracked slabs, no lava, no red. Mean brightness "
                   "about 70%."),
    # Caves: a mid-value warm clay road between the pale lilac floor and the dark walls
    "t_road_clay": ("CrystalCaves", "t_cobble",
                    "A cave mine road: packed warm clay earth (#9A6E4E to #C89A72) with broad patches of larger "
                    "flat worn stones set into it, fine gravel, soft edges between stone and clay, no crystals, no "
                    "glow. Mean brightness about 55%, warm and clearly orange-brown, not grey."),
    # Forest: a calmer forest-floor road, broad packed earth, few leaves
    "t_road_forest": ("CursedForest", "t_forest_dirt",
                      "A forest road of packed earth: broad soft patches of warm brown dirt (#7A5A3C to #B08A60) "
                      "with a few clusters of larger worn flat stones, a scatter of small pebbles and only a few "
                      "fallen leaves, faint wheel-worn tracks. Calm: no twigs, no roots, no dark holes. Mean "
                      "brightness about 50%."),
    # the Forest's outer hills: from far above, a canopy of tree crowns so the wood goes on over the ridge
    "t_far_canopy": ("CursedForest", "leaves",
                     "A dense forest canopy seen from high above: many rounded tree crowns of different sizes packed "
                     "edge to edge, each crown a soft painted ball of leaf clusters lit from the top-left, deep "
                     "shade between crowns. Muted forest greens (#2C4A2C to #6E9A50) with a few crowns in dusky "
                     "olive and one or two in autumn ochre. No ground, no paths, no sky visible."),
}


def paint(names):
    import importlib.util
    path = r"C:\Projekte\dungeon-defender\art\tripo\pipeline.py"
    spec = importlib.util.spec_from_file_location("tripo_pipeline", path)
    pipe = importlib.util.module_from_spec(spec)
    sys.path.insert(0, os.path.dirname(path))
    spec.loader.exec_module(pipe)
    for name in names:
        target = os.path.join(TEX, name + ".png")
        if os.path.exists(target):
            print("have", name)
            continue
        map_id, old, brief = PAINTINGS[name]
        refs = [os.path.join(TEX, old + ".png"), os.path.join(BEAUTY, f"target-{map_id}-hero.jpg")]
        prompt = (STYLE + brief + "\nPicture 1 is the old tile it replaces (match its brush style, not its colours). "
                  "Picture 2 is a painting of the whole map for the mood and palette only; do not copy its view. "
                  f"Use your image generation tool, square format, and save the image as {name}.png in the current "
                  "folder. Reply only with the file path.")
        model = pipe.codex_image(prompt, refs, target, TEX)
        img = Image.open(target).convert("RGB")
        img = img.resize((1024, 1024), Image.LANCZOS)
        img.save(target)
        print("painted", name, "by", model, pipe.EFFORT, flush=True)
        with open(os.path.join(BEAUTY, "log.md"), "a", encoding="utf-8") as f:
            f.write(f"- {time.strftime('%Y-%m-%d %H:%M')} art/textures/{name}.png painted by {model} ({pipe.EFFORT})\n")


def seamless(img):
    """blends the tile into a half-shifted copy of itself across a cross at the centre, so its edges meet"""
    a = np.asarray(img).astype(np.float32)
    h, w = a.shape[:2]
    b = np.roll(np.roll(a, h // 2, 0), w // 2, 1)
    y = np.abs(np.linspace(-1, 1, h))[:, None]
    x = np.abs(np.linspace(-1, 1, w))[None, :]
    m = np.clip((np.maximum(x, y) - 0.72) / 0.28, 0, 1)[..., None]  # 1 at the edges: take the shifted copy there
    return Image.fromarray((a * (1 - m) + b * m).clip(0, 255).astype(np.uint8))


def maps(names):
    for name in names:
        src = os.path.join(TEX, name + ".png")
        img = Image.open(src).convert("RGB")
        lum = np.asarray(ImageOps.grayscale(img).filter(ImageFilter.GaussianBlur(2.5))).astype(np.float32) / 255
        # height from brightness: stones are lighter than their joints; wrap-around gradients keep it tileable
        strength = 2.2
        dx = (np.roll(lum, -1, 1) - np.roll(lum, 1, 1)) * strength
        dy = (np.roll(lum, -1, 0) - np.roll(lum, 1, 0)) * strength
        n = np.dstack([-dx, dy, np.ones_like(lum)])
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(os.path.join(TEX, name + "_n.png"))
        # rough everywhere (matte paint), the joints a touch rougher than the stone tops
        r = 0.88 + (0.5 - lum) * 0.12
        Image.fromarray((np.clip(r, 0.75, 1) * 255).astype(np.uint8)).save(os.path.join(TEX, name + "_r.png"))
        print("maps", name)


if __name__ == "__main__":
    if sys.argv[1:2] == ["maps"]:
        maps(sys.argv[2:] or list(PAINTINGS))
    else:
        paint(sys.argv[1:] or list(PAINTINGS))
