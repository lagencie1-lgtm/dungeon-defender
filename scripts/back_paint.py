"""Paints the plain back of a gear piece in the look of its front (2026-12-25, the 20 cycles), the way art/tripo/chest_back.py did it
for the chests: the back view goes to the painter with the front beside it, the painting is thrown on from behind only.
  python scripts/back_paint.py <key> ...      what: BACKS below; result art/cycles/<key>.fbx + <key>_paint.png"""
import concurrent.futures as cf, json, os, shutil, sys
sys.argv, keys = sys.argv[:1], sys.argv[1:]
import redo_paint as R
sys.path.insert(0, os.path.join(R.ROOT, "art", "tripo"))
import chest_back as B
R.AGAIN = False
C = os.path.join(R.ROOT, "art", "cycles")
T = "art/tripo/"
BACKS = {   # key: (mesh, live paint, what it is, what its back shows)
    "gear_helm": ("art/cycles/gear_helm.fbx", T + "gear_helm/game/final_paint.png", "a knight's helm of blue-grey steel with warm brass bands and a white plume",
                  "blue-grey steel plates like the front, the brass band running over the top down to the neck, a second brass band round the back at ear height with four rivets, an overlapping neck plate with a brass edge; the white plume stays white"),
    "gear_helm_cinderforge": ("art/cycles/gear_helm_cinderforge.fbx", T + "sets/Cinderforge/helm/game/tripo_paint_1024.png", "an ember-forged helm of dark iron with copper bands and thin glowing cracks",
                  "dark iron plates like the front with two or three thin glowing orange cracks, the copper band running over the top down to the neck, copper edge with rivets at the bottom, an overlapping neck plate"),
    "gear_helm_hearthwatch": ("art/cycles/gear_helm_hearthwatch.fbx", "../dd-helm-fit/art/tripo/sets/Hearthwatch/helm/game/final_paint.png", "a guard's helm of brushed bronze-grey steel with a red crest and a red neck cloth",
                  "clean bronze-grey steel plates, one bronze band round the back at ear height with four rivets, one bronze ridge under the crest down to the neck, a neat leather neck strap with one buckle in the middle, clean red cloth with soft folds; the red crest with clear layered feathers"),
    "gear_helm_riftkeeper": (T + "sets/Riftkeeper/helm/game/final.fbx", T + "sets/Riftkeeper/helm/game/tripo_paint_1024.png", "a pale amethyst crystal knight's helm with light rose-silver bands and violet crystals",
                  "pale amethyst plates like the front, two rose-silver bands crossing at the back, a small violet diamond where they cross, a rose-silver edge at the bottom; the crystals stay violet"),
    "gear_chestplate": (T + "gear_chestplate/game/final.fbx", T + "gear_chestplate/game/final_paint.png", "a knight's chestplate of blue-grey steel with warm brass edges and a brown leather belt",
                  "blue-grey steel back plates like the front, a raised spine ridge, brass edges round the shoulder plates and along the lower rib plates, two brown leather straps with brass buckles, the leather belt all round"),
}
PROMPT = """Image 1 is the BACK of a game armour piece: {what}, drawn from straight behind on a white background. Image 2 is the same piece from the
FRONT. The back is a plain or smeared area. Use your image generation tool to repaint image 1 so the back is as clean and as designed as the front.
What the back shows: {back}.
- Keep the outline EXACTLY: the same shape, size and position on the canvas, nothing outside it, the background pure white, the same square canvas.
- Exactly the style, colours, light and brushwork of image 2 (hand-painted, soft shading, one crisp highlight along each edge, broad calm surfaces).
- Left and right mirror each other; bands are level and the middle ridge is in the exact middle.
- Follow the raised edges you can see in image 1. A few big clear shapes, no tiny noise, no text, no new symbols, no person.
Save the picture as {{name}} in the current folder. Reply only with the file name."""


def one(key):
    fbx, live, what, back = BACKS[key]
    b = os.path.join(R.T, "back_" + key)
    os.makedirs(b, exist_ok=True)
    j = lambda n: os.path.join(b, n)
    shutil.copy(os.path.join(R.ROOT, fbx), j("model.fbx"))
    shutil.copy(os.path.join(R.ROOT, live), j("model_paint.png"))
    for n, az in (("back.png", 90), ("front.png", -90)):
        B.render(j("model.fbx"), j(n), az)
        B.white(j(n))
    if "--views" in FLAGS:
        return
    if not os.path.exists(j("back_painted.png")) or "--again" in FLAGS:
        R.codex(key + "_back", PROMPT.format(what=what, back=back), j("back_painted.png"), [j("back.png"), j("front.png")])
    json.dump([{"image": "back_painted.png", "azimuth": 90, "elevation": B.EL}], open(j("views.json"), "w"))
    B.blender(os.path.join(R.ROOT, "art", "blender", "project_paint.py"), "--", j("model.fbx"), j("model_paint.png"), j("views.json"), j("out_paint.png"), "1024")
    os.makedirs(j("after"), exist_ok=True)
    shutil.copy(j("model.fbx"), j("after/model.fbx"))
    shutil.copy(j("out_paint.png"), j("after/model_paint.png"))
    for n, az in (("after_back.png", 90), ("after_front.png", -90), ("after_side.png", 0)):
        B.render(j("after/model.fbx"), j(n), az)
        B.white(j(n))
    if os.path.abspath(os.path.join(R.ROOT, fbx)) != os.path.join(C, key + ".fbx"):
        shutil.copy(j("model.fbx"), os.path.join(C, key + ".fbx"))
    shutil.copy(j("out_paint.png"), os.path.join(C, key + "_paint.png"))
    print("DONE", key, flush=True)


FLAGS = [k for k in keys if k.startswith("--")]
if __name__ == "__main__":
    with cf.ThreadPoolExecutor(3) as ex:
        for k, r in [(k, ex.submit(one, k)) for k in keys if not k.startswith("--")]:
            try:
                r.result()
            except BaseException as e:  # noqa: BLE001
                print("FAILED", k, str(e)[-400:], flush=True)
