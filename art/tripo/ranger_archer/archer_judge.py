"""Judge the split archer (archer_split.py): the pipeline's blind Codex judge vs the live archer at phone size (3 runs,
coin flip), then one more question on the drawn pose: does it read as an archer drawing, and is anything broken,
floating or holed? Run: python art/tripo/ranger_archer/archer_judge.py"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import pipeline as P  # noqa: E402

ID, LABEL = "ranger_archer", "split"
d = P.folder(ID)
fbx = os.path.join(d, "game", "split", "split.fbx")
P.render(fbx, d, LABEL)
json.dump(dict(id=ID, label=LABEL, tris=sum(v["tris"] for k, v in json.load(open(os.path.join(d, "game", "split",
          "split_parts.json"))).items() if k != "fit"), kit="split.fbx: Head, Body, ArmL, ArmR, Bow, Quiver", live=True),
          open(os.path.join(d, f"{LABEL}_renders.json"), "w"), indent=1)
P.cmd_judge(ID, LABEL)

POSE = """Picture 1 is the concept painting of the archer who stands on the Ranger tower of our friendly tower defence
game for 9-13 year olds. Picture 2 is the 3D archer at rest, picture 3 the same archer in the pose the game moves him
into on every shot, seen from the game's camera above his side (bow arm raised toward the target, string arm drawn back; the game animates between the two).
Picture 4 shows the moving parts in flat colours (red head, grey body, blue bow arm, green string arm, yellow bow,
purple quiver). Judge only the moving version as a 9-13 year old would see it on a phone. Answer in JSON only:
{"reads_as_drawing": 1-10, "clean_parts": 1-10, "flaws": ["short", "..."]}
clean_parts: 10 = no holes, gaps, floating or torn pieces where the parts meet when they move."""
g = os.path.join(d, "game", "split")
m, text = P.codex_text(POSE, [P.ITEMS[ID]["painting"], os.path.join(g, "split_rest.png"), os.path.join(g, "split_drawn_side.png"),
                              os.path.join(g, "split_labels_drawn_side.png")], P.JUDGE_MODEL)
j = P.parse_json(text)
json.dump(dict(judge=m, **j), open(os.path.join(d, "split_pose_judge.json"), "w"), indent=1)
P.log(ID, f"pose judge split [{m}]: {j}")
print("POSE", m, j)
