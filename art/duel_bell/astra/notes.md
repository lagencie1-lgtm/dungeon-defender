# Bell Tower · The Winged Chime

The open timber frame lets players see the flared brass bell and its heavy clapper from across the map. A pair of wings spreads from the cream star on each face of the bell, tracing the path of its stunning toll around the tower.

## Shape

I built the tower from scratch in Blender 5.3 with `craft.py`. I revolved a hollow bell profile with a rolled lip, then added the crown, clapper, rivets and star medallions. The four tapered posts lean inward above a deck of individual boards and two courses of uneven stone. Three staggered rows of curved shingles sweep up at the corners, with a matching forked pennant on the ridge.

## Paint

I used NumPy to paint one 1024 × 1024 base-colour atlas. Warped strokes follow the grain around knots in the timbers. Dark bands sit under overlapping shingles, broken highlights follow their worn noses, and warm mottled patches distinguish the stones. The bell has its own wraparound strip with brushed gold reflections, engraved lines, feather shapes and shadows beneath the studs. Both meshes share this embedded image.

## Review

I made and inspected **eight render rounds**. The first six established the silhouette, exposed the clapper, added the wing motif, cleared the swing, tightened the footprint and refined the paint. The last two varied the grain, softened the brass highlights and tucked the top shingles below the ridge caps. The final photos in `shots` came from the full supplied rig.

The export contains 19,348 triangles across `Body` and `Skin_bell`. It measures 7.43 × 7.38 × 10.74 studs with its base at Z = 0. The swing pivot is at (0, 0, 6.82) in Blender. On reimport, the bell and frame had no intersecting triangles at 177 positions from −22° through +22° about Y in 0.25° steps. The closed shells also passed edge and signed-volume checks.
