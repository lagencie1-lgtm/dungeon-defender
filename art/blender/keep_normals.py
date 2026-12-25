"""A model's own smooth shading through a cut (2026-12-25: after cutting faces with bmesh the stored normals pointed anywhere and the
paint showed dark and light three-cornered patches). stash() before the cut, restore() after it; new faces get fresh normals."""
import bpy
import numpy as np
NAME = "kept_normal"


def stash(me):
    n = np.zeros(len(me.loops) * 3, np.float32)
    me.corner_normals.foreach_get("vector", n)
    if NAME in me.attributes: me.attributes.remove(me.attributes[NAME])
    me.attributes.new(NAME, "FLOAT_VECTOR", "CORNER").data.foreach_set("vector", n)
    if "custom_normal" in me.attributes: me.attributes.remove(me.attributes["custom_normal"])


def restore(me):
    n = np.zeros(len(me.loops) * 3, np.float32)
    me.attributes[NAME].data.foreach_get("vector", n); n = n.reshape(-1, 3)
    l = np.linalg.norm(n, axis=1); ok = l > 0.3; n[ok] /= l[ok, None]; n[~ok] = 0
    me.attributes.remove(me.attributes[NAME])
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    me.normals_split_custom_set([tuple(q) for q in n]); me.update()
