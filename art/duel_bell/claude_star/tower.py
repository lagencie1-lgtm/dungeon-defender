# ---- the tower. Front is -Y, 1 unit = 1 stud.
PIVOT = Vector((0, 0, 6.72)); RZ = 7.36; RW = 2.74; RH = 2.74; UP = .37; DECK = 1.3
PX, PY = 2.10, 2.34            # post feet; they lean in a little toward the top
rad = math.radians

def arc_stone(r0, r1, a0, a1, z0, z1, tilt=0., bev=.11, gap=.05, jit=.05, mat="stone", cuts=1, uvw=1):
    rm = (r0 + r1) / 2; L = (a1 - a0) * r1 - gap
    bm, ed = bevelled((L, r1 - r0 - gap * .5, z1 - z0), (cuts, 0, 0), bev, 2, jit)
    s = U(0, 99); am = (a0 + a1) / 2; dz = U(-.05, .05)
    def f(c):
        c = c + noise.noise_vector(c * .9 + Vector((s, 0, 0))) * .10
        r = rm + c.y; a = am + c.x / r1
        return Vector((r * math.cos(a), r * math.sin(a), max(0, (z0 + z1) / 2 + c.z + (dz if c.z > 0 else 0) + tilt * c.y * (c.z > 0))))
    return finish(bm, mat, f, "Body", ed, uvw=uvw)

def ring(r0, r1, n, z0, z1, off=0., **k):
    cuts = [off + 2 * math.pi * (i + U(-.13, .13)) / n for i in range(n)]
    for i in range(n): arc_stone(r0, r1, cuts[i], cuts[i + 1] if i + 1 < n else cuts[0] + 2 * math.pi, z0, z1, **k)

# foot: two rough courses, and a floor whose stones lie in rings, pushed up like ripples by years of tolling
ring(2.70, 3.64, 13, 0, .72, .1, uvw=.85)
ring(2.58, 3.48, 11, .66, 1.30, .35, uvw=.9)
ring(1.42, 2.66, 9, .75, 1.22, .2, tilt=.16, uvw=.7)
lathe([(0, .8), (1.40, .8), (1.40, 1.20), (1.28, 1.33), (1.06, 1.33), (.96, 1.24), (.60, 1.24), (.50, 1.36), (0, 1.40)], 18, T((0, 0, 0)), "stone", edges=(3, 4, 7), uvw=.7, tone=(.4, .9, .35), wob=.05)

# four crooked posts in brass shoes
posts = {}
for sx in (-1, 1):
    for sy in (-1, 1):
        a = Vector((sx * PX, sy * PY, DECK - .1)); b = Vector((sx * (PX - .22), sy * (PY - .1), 7.0 + UP))
        bend = Vector((sx * U(.03, .12), sy * U(.0, .08), 0)); posts[sx, sy] = (a, b, bend)
        beam(a, b, .70, .70, .58, .58, "wood", bend, bev=.12, cuts=4, wob=.09, roll=U(-.06, .06))
        d = (b - a).normalized()
        at = lambda z: a + (b - a) * ((z - a.z) / (b.z - a.z)) + bend * (4 * ((z - a.z) / (b.z - a.z)) * (1 - (z - a.z) / (b.z - a.z)))
        beam(at(1.22), at(1.86), .98, .98, .90, .90, "brass", bev=.12, cuts=0, wob=.03, uvw=.8)
        beam(at(4.82), at(5.12), .82, .82, .80, .80, "brass", bev=.07, cuts=0, wob=.02, uvw=.8)
        for q in ((sx, 0, 0), (0, sy, 0)):
            rivet(at(1.55) + Vector(q) * .47, q, .17); rivet(at(4.97) + Vector(q) * .40, q, .11)

# frame: beams front and back carry the bell, beams left and right tie the posts
for sy in (-1, 1):
    y = sy * (PY - .12)
    beam((-2.75, y, 6.42 + UP), (2.75, y, 6.42 + .10 * sy + UP), .62, .78, mat="wood", bend=(0, 0, .10), bev=.12, cuts=3, wob=.07)
    for sx in (-1, 1):
        beam((sx * 2.46, y, 6.42 + UP), (sx * 2.92, y, 6.42 + UP), .74, .90, mat="brass", bev=.09, cuts=0, uvw=.8)
        rivet((sx * 2.69, y + sy * .37, 6.42 + UP), (0, sy, 0), .14)
        # curved braces, front and back
        c = curve([(sx * 1.86, y, 4.95 + UP), (sx * 1.62, y, 5.55 + UP), (sx * 1.02, y, 6.10 + UP)], 3)
        tube(c, .27, "woodd", 6, flat=1, uvw=.8)
    # axle end: a brass hub with a ring
    lathe([(0, -.1), (.50, -.1), (.52, .10), (.43, .20), (.30, .20), (.27, .30), (.16, .36), (0, .38)], 12, aim((0, y + sy * .30, 6.45 + UP), (0, sy, 0)), "brass", edges=(3, 5), uvw=1.1, disc=True)
for sx in (-1, 1):
    x = sx * (PX - .2)
    beam((x, -2.6, 6.95 + UP), (x, 2.6, 6.95 + UP), .55, .5, mat="woodd", bev=.1, cuts=1, wob=.06)
    for sy in (-1, 1): tube(curve([(x, sy * 1.86, 5.25 + UP), (x, sy * 1.65, 5.85 + UP), (x, sy * 1.1, 6.72 + UP)], 3), .24, "woodd", 6, uvw=.7)

# ---- the bell (swings around the Y axis through PIVOT)
BS = 1.03
PR = [(0, -.50), (.42, -.50), (.80, -.58), (1.02, -.76), (1.10, -.98), (1.20, -1.02), (1.21, -1.12), (1.12, -1.17), (1.16, -1.55), (1.24, -1.95),
      (1.36, -2.32), (1.50, -2.60), (1.62, -2.66), (1.64, -2.78), (1.60, -2.84), (1.74, -3.08), (1.93, -3.27), (1.97, -3.40), (1.90, -3.50),
      (1.72, -3.44), (1.48, -2.95), (1.18, -2.2), (1.0, -1.2), (0, -.95)]
lathe([(r * BS, z * BS + .02) for r, z in PR], 30, Matrix.Translation(PIVOT), "bell", "Skin_bell", edges=(5, 6, 12, 13, 16, 17), uvw=1.5, tone=(.5, .5, .5))
band = [(1.13, -1.62), (1.24, -1.60), (1.33, -2.03), (1.24, -2.12), (1.10, -1.9)]
band = [(r * BS, z * BS + .02) for r, z in band]
lathe(band + [band[0]], 32, Matrix.Translation(PIVOT), "enamel", "Skin_bell", edges=(1, 2), uvw=1.4, tone=(.4, .2, .6))
keep_random = random.getstate()
for k in (1, 4, 7, 10):
    a = 2 * math.pi * (k + .5) / 12; d = Vector((math.cos(a), math.sin(a), .22))
    rivet(PIVOT + Vector((1.31 * math.cos(a), 1.31 * math.sin(a), -1.865)), d, .13, "Skin_bell")
beam(PIVOT + Vector((0, -1.66, .02)), PIVOT + Vector((0, 1.66, .02)), .74, .80, mat="wood", bend=(0, 0, .10), bev=.13, cuts=2, owner="Skin_bell")
for y in (-1.15, 1.15): beam(PIVOT + Vector((0, y - .15, .05)), PIVOT + Vector((0, y + .15, .05)), .88, .94, mat="brass", bev=.08, cuts=0, owner="Skin_bell")
for y in (-.42, .42): beam(PIVOT + Vector((0, y - .17, -.05)), PIVOT + Vector((0, y + .17, -.05)), .92, 1.06, mat="brass", bev=.1, cuts=0, owner="Skin_bell")
# star emblem on all four sides: brass rim, enamel field, thick cream star
for q in range(4):
    a = q * math.pi / 2; n = Vector((math.sin(a), -math.cos(a), .25)).normalized(); up = (Vector((0, 0, 1)) - n * n.z).normalized()
    at = PIVOT + Vector((math.sin(a) * 1.27, -math.cos(a) * 1.27, -1.93))
    M = Matrix((up.cross(n), up, n)).transposed().to_4x4(); M.translation = at
    lathe([(0, -.40), (.74, -.40), (.78, .05), (.70, .17), (.57, .15), (.55, .06), (0, .06)], 14, M, "brass", "Skin_bell", edges=(2, 3), uvw=1.3, tone=(.8, .5, .55), disc=True)
    lathe([(0, 0), (.565, 0), (.565, .09), (0, .10)], 14, M, "enamel", "Skin_bell", uvw=1.3, tone=(.4, .2, 1.), disc=True)
    bm = bmesh.new(); lo, hi = [], []
    for k in range(8):
        r = .53 if k % 2 == 0 else .19; t = k * math.pi / 4
        lo.append(bm.verts.new((r * math.sin(t), r * math.cos(t), .08))); hi.append(bm.verts.new((r * .97 * math.sin(t), r * .97 * math.cos(t), .15)))
    top = bm.verts.new((0, 0, .27)); bm.verts.index_update()
    for k in range(8):
        m = (k + 1) % 8; bm.faces.new((lo[k], lo[m], hi[m], hi[k])); bm.faces.new((hi[k], hi[m], top))
    bm.faces.new(lo[::-1])
    finish(bm, "cream", lambda c, M=M: M @ c, "Skin_bell", {top.index: 1., **{v.index: .5 for v in hi}}, tone=(.5, .1, .7), smooth=False, uvw=1.3)
# clapper: hangs well below the rim, so a player sees what rings
tube([PIVOT + Vector((0, 0, z)) for z in (-.9, -2., -4.2)], .13, "iron", 6, "Skin_bell", uvw=.6)
lathe([(0, -.56), (.20, -.54), (.30, -.44), (.33, -.36), (.52, -.22), (.58, .02), (.47, .28), (.24, .44), (.20, .56), (0, .60)], 14, Matrix.Translation(PIVOT + Vector((0, 0, -4.42))), "iron", "Skin_bell", edges=(3, 5), uvw=1.1, tone=(.5, .5, .5))
random.setstate(keep_random)

# ---- the roof: a swooping, slightly crooked hat of thick shingles
def hat(side, u, s, lift=0.):
    """side 0-3, u -1..1 along the eave, s 0 (eave) .. 1 (tip)"""
    W = lambda s: RW * (1 - s) ** 1.62 + .20 * s + .10 * (1 - s) + .08 * math.sin(s * 9) * (1 - s)
    Z = lambda s: RZ + RH * max(s, 1e-6) ** .92
    w, z = W(s), Z(s); ds = 4e-3; drop = .20 * abs(u) ** 3 * (1 - s) ** 4             # corners curl up
    nx, nz = Z(s + ds) - Z(s - ds), W(s - ds) - W(min(1, s + ds)); k = math.hypot(nx, nz) or 1
    c = Vector((u * (w + lift * .5), -(w + lift * nx / k), z + lift * nz / k + drop))
    c = Matrix.Rotation(side * math.pi / 2 + .16 * s, 3, "Z") @ c
    b = max(0, s - .25) / .75
    return c + Vector(((.62 * b ** 2), -.12 * b ** 2, -.06 * b ** 2))
rows = [(0, .25, 6), (.185, .43, 5), (.36, .61, 4), (.54, .79, 3), (.72, .985, 2)]
for sd in range(4):
    for ri, (s0, s1, n) in enumerate(rows):
        es = [-1 + 2 * i / n + (U(-.05, .05) if 0 < i < n else 0) for i in range(n + 1)]
        for i in range(n):
            u0, u1 = es[i], es[i + 1]; NX, NY = 4, 3 if ri < 3 else 2; dy = U(-.03, .02); hh = U(.0, .05); tw = U(-.02, .02)
            bm = bmesh.new(); lay = bm.loops.layers.uv.verify(); bm.faces.layers.int.new('und'); top, bot, loc, ed, UV = {}, {}, {}, {}, {}
            th = .17
            for a in range(NX + 1):
                for b in range(NY + 1):
                    x = a / NX * 2 - 1; t = b / NY
                    inx = .985 - .06 * (1 - t) - (.10 * (1 - t) ** 4)
                    u = (u0 + u1) / 2 + (u1 - u0) / 2 * x * inx
                    s = s0 + dy + tw * x + (s1 - s0) * t + (.035 * abs(x) ** 3 * (1 - t) ** 2)      # rounded lower edge
                    s = max(-.02 if ri else -.0, min(.985, s)); crown = .05 * (1 - x * x)
                    lift = .06 + (.16 + hh) * (1 - t) + crown
                    top[a, b] = bm.verts.new(hat(sd, u, max(0, s), lift + th * (.75 if a in (0, NX) or b == 0 else 1)))
                    bot[a, b] = bm.verts.new(hat(sd, u, max(0, s), lift - .04)) if (a in (0, NX) or b in (0, NY)) else None
                    loc[top[a, b]] = Vector(((u - u0) * 2.4, t * 1., 0)); 
                    W, H = (u1 - u0) * 1.5 * (1 - s0) + .1, (s1 - s0) * 4; gx = (a == NX) - (a == 0); gy = (b == NY) - (b == 0)
                    UV[top[a, b]] = (a / NX * W, t * H); UV[bot[a, b]] = (a / NX * W + gx * .17, t * H + gy * .17)
                    if bot[a, b]: loc[bot[a, b]] = Vector(((u - u0) * 2.4, t - .1, .3))
            bm.verts.index_update()
            for (a, b), v in top.items():
                if b == 0 or a in (0, NX): ed[v.index] = 1. if b == 0 else .55
            for a in range(NX):
                for b in range(NY): bm.faces.new((top[a, b], top[a + 1, b], top[a + 1, b + 1], top[a, b + 1]))
            rim = [(a, 0) for a in range(NX)] + [(NX, b) for b in range(NY)] + [(a, NY) for a in range(NX, 0, -1)] + [(0, b) for b in range(NY, 0, -1)]
            for p, q in zip(rim, rim[1:] + rim[:1]): bm.faces.new((bot[p], bot[q], top[q], top[p]))
            un = bm.faces.new([bot[p] for p in rim][::-1]); un[bm.faces.layers.int['und']] = 1
            for f in bm.faces:
                for l in f.loops: l[lay].uv = UV[l.vert]
            tb = {tuple(round(c, 4) for c in v.co): l for v, l in loc.items()}
            finish(bm, "tile", None, "Body", ed, loc=lambda c: tb.get(tuple(round(q, 4) for q in c), c), uvw=1.05 if ri < 3 else .9, own=True)
# the boards under the roof (seen from below) and the eave beams
bm = bmesh.new(); lay = [[bm.verts.new(hat(sd, -1, s, -.10)) for sd in range(4)] for s in (0.01, .1, .2, .32, .45, .58, .7, .84, .97)]
for a, b in zip(lay, lay[1:]):
    for k in range(4): bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
bm.faces.new(lay[0][::-1]); bm.faces.new(lay[-1]); finish(bm, "dark", smooth=False, uvw=.35)
for sd in range(4):
    M = Matrix.Rotation(sd * math.pi / 2, 3, "Z")
    beam(M @ Vector((-RW + .3, -RW + .4, RZ)), M @ Vector((RW - .3, -RW + .4, RZ)), .34, .36, mat="woodd", bev=.08, cuts=1, wob=.05, uvw=.7)
    # ridge: a thick bent timber on each hip that ends in a brass horn curling up
    pts = [hat(sd, -1, s, .24) for s in (.05, .2, .36, .52, .68, .84, .97)]
    tube(pts, .21, "woodd", 6, rs=[1.1 - .08 * i for i in range(7)], uvw=.8)
    e0 = hat(sd, -1, .10, .26); e1 = hat(sd, -1, 0, .24); out = Vector((e1.x, e1.y, 0)).normalized()
    out2 = out
    horn = curve([e0, e1, e1 + out * .30 + Vector((0, 0, .03)), e1 + out * .56 + Vector((0, 0, .30)), e1 + out * .58 + Vector((0, 0, .74))], 3)
    tube(horn, .27, "brass", 7, rs=[1.04, 1.10, 1.14, 1.16, 1.14, 1.10, 1.03, .95, .85, .72, .55, .36, .10], uvw=1)
# finial
tip = hat(0, 0, .985); ax = Vector((.16, -.03, 1)).normalized()
lathe([(0, -.35), (.46, -.35), (.50, -.12), (.36, .02), (.20, .08), (.18, .22), (.34, .32), (.37, .50), (.28, .68), (.10, .80), (0, .96)], 12, aim(tip, ax), "brass", edges=(2, 6, 7), uvw=1.1)

# rope with a red grip: somebody has to pull it
rp = curve([(-1.28, -2.78, 6.66), (-1.38, -2.92, 5.9), (-1.32, -2.94, 4.8), (-1.44, -2.96, 3.8)], 4)
tube(rp, .115, "rope", 6, uvw=.9)
lathe([(0, -.30), (.12, -.30), (.24, -.2), (.20, .1), (.13, .26), (0, .3)], 9, aim((-1.28, -2.66, 6.80), (0, -.4, 1)), "rope", uvw=.8)
lathe([(0, .42), (.13, .42), (.22, .30), (.20, .1), (.17, 0), (.27, -.14), (.33, -.52), (.27, -.60), (0, -.52)], 10, aim((-1.46, -2.96, 3.62), (.06, 0, 1)), "red", edges=(2, 6), uvw=1)
lathe([(0, .10), (.23, .10), (.25, 0), (.23, -.10), (0, -.10)], 10, aim((-1.46, -2.96, 3.62), (.06, 0, 1)), "brass", edges=(2,), uvw=.8)

# grass at the foot
for a, s in ((-118, 1.), (-40, .9), (28, 1.05), (95, .85), (150, 1.)):
    c = Vector((math.cos(rad(a)), math.sin(rad(a)), 0)) * 3.56
    for k in range(5):
        b = rad(a) + (k - 2.) * .5 + U(-.1, .1); d = Vector((math.cos(b), math.sin(b), 0)); h = U(.62, .95) * s; o = d * U(.10, .16)
        side = Vector((-d.y, d.x, 0)); w = .17 * s; bm = bmesh.new(); V = []
        for t, ww, r, z in ((0, .7, 0, -.0), (.45, 1.15, .13, .55), (1, .06, .34, 1.)):
            p = c + o + d * r * s * .5 + Vector((0, 0, z * h + .02))
            V.append([bm.verts.new(p - side * w * ww), bm.verts.new(p + d * .05 + Vector((0, 0, .05))), bm.verts.new(p + side * w * ww), bm.verts.new(p - d * .06 - Vector((0, 0, .02)))])
        for A, B in zip(V, V[1:]):
            for i in range(4): bm.faces.new((A[i], A[(i + 1) % 4], B[(i + 1) % 4], B[i]))
        bm.faces.new(V[0][::-1]); bm.faces.new(V[-1])
        bm.verts.index_update(); finish(bm, "leaf", None, "Body", {1: .3, 5: .9, 9: 1.}, loc=lambda q, c=c: q - c, uvw=.6, smooth=False)
