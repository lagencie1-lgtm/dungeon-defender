# ---- the paint: every surface is a value (light, creases, worn edges, strokes) read through a 6-step colour ramp
def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c) + (1,)

class G:
    def __init__(s, name):
        s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.t = s.m.node_tree; s.t.nodes.clear()
        s.loc = s.attr("loc", "Vector"); s.edge = s.attr("edge", "Fac")
        x = s.n("ShaderNodeSeparateXYZ"); s.l(s.attr("rnd", "Vector"), x.inputs[0]); s.r = x.outputs
        x = s.n("ShaderNodeSeparateXYZ"); s.l(s.loc, x.inputs[0]); s.p = x.outputs
        s.geo = s.n("ShaderNodeNewGeometry")
        x = s.n("ShaderNodeSeparateXYZ"); s.l(s.geo.outputs["Position"], x.inputs[0]); s.w = x.outputs
    def n(s, k): return s.t.nodes.new(k)
    def l(s, a, b):
        if isinstance(a, (int, float)): b.default_value = a
        elif isinstance(a, tuple): b.default_value = a
        else: s.t.links.new(a, b)
    def attr(s, n, o):
        a = s.n("ShaderNodeAttribute"); a.attribute_name = n; return a.outputs[o]
    def m_(s, op, a, b=0.0, c=0.0, clamp=False):
        x = s.n("ShaderNodeMath"); x.operation = op; x.use_clamp = clamp
        for v, i in zip((a, b, c), x.inputs): s.l(v, i)
        return x.outputs[0]
    def add(s, *a):
        o = a[0]
        for b in a[1:]: o = s.m_("ADD", o, b)
        return o
    def mul(s, a, b): return s.m_("MULTIPLY", a, b)
    def rng(s, v, a, b, c=0., d=1., smooth=True):
        x = s.n("ShaderNodeMapRange"); x.interpolation_type = "SMOOTHSTEP" if smooth else "LINEAR"
        for q, i in zip((v, a, b, c, d), x.inputs[:5]): s.l(q, i)
        return x.outputs[0]
    def vec(s, x, y, z):
        c = s.n("ShaderNodeCombineXYZ")
        for v, i in zip((x, y, z), c.inputs): s.l(v, i)
        return c.outputs[0]
    def sc(s, v, k, off=None):
        x = s.n("ShaderNodeVectorMath"); x.operation = "MULTIPLY"; s.l(v, x.inputs[0]); x.inputs[1].default_value = k
        y = s.n("ShaderNodeVectorMath"); y.operation = "ADD"; s.l(x.outputs[0], y.inputs[0])
        k = s.mul(s.r[0], 37.); s.l(s.vec(k, s.mul(s.r[1], 19.), k), y.inputs[1]); return y.outputs[0]
    def noise(s, v, scale=1., det=3., rough=.5, dist=0.):
        x = s.n("ShaderNodeTexNoise"); s.l(v, x.inputs["Vector"]); x.inputs["Scale"].default_value = scale
        x.inputs["Detail"].default_value = det; x.inputs["Roughness"].default_value = rough; x.inputs["Distortion"].default_value = dist
        return x.outputs[0]
    def dabs(s, v, scale):
        """brush dabs: soft voronoi cells pushed about by noise, each cell one value"""
        nn = s.n("ShaderNodeTexNoise"); s.l(v, nn.inputs["Vector"]); nn.inputs["Scale"].default_value = scale * .9
        a = s.n("ShaderNodeVectorMath"); a.operation = "MULTIPLY_ADD"; s.l(nn.outputs[1], a.inputs[0]); a.inputs[1].default_value = (.9 / scale,) * 3; s.l(v, a.inputs[2])
        x = s.n("ShaderNodeTexVoronoi"); x.feature = "SMOOTH_F1"; s.l(a.outputs[0], x.inputs["Vector"]); x.inputs["Scale"].default_value = scale
        x.inputs["Smoothness"].default_value = .35
        y = s.n("ShaderNodeSeparateXYZ"); s.l(x.outputs["Color"], y.inputs[0]); return y.outputs[0]
    def light(s, h=None, k=.3, dist=.1):
        b = s.n("ShaderNodeBump")
        if h is not None: s.l(h, b.inputs["Height"])
        b.inputs["Strength"].default_value = k; b.inputs["Distance"].default_value = dist
        x = s.n("ShaderNodeSeparateXYZ"); s.l(b.outputs[0], x.inputs[0]); s.nz = x.outputs
        d = s.n("ShaderNodeVectorMath"); d.operation = "DOT_PRODUCT"; s.l(b.outputs[0], d.inputs[0])
        d.inputs[1].default_value = Vector((-.25, -.2, .95)).normalized(); return d.outputs["Value"]
    def ao(s, d=1.0):
        a = s.n("ShaderNodeAmbientOcclusion"); a.samples = 12; a.inputs["Distance"].default_value = d
        return a.outputs["AO"]
    def ramp(s, v, cols, pos=(0, .22, .42, .6, .8, 1)):
        r = s.n("ShaderNodeValToRGB"); e = r.color_ramp.elements
        while len(e) < len(cols): e.new(.5)
        for q, c, p in zip(e, cols, pos): q.position = p; q.color = srgb(c)
        r.color_ramp.interpolation = "B_SPLINE" if False else "LINEAR"; s.l(v, r.inputs[0]); return r.outputs[0]
    def mix(s, f, a, b):
        x = s.n("ShaderNodeMix"); x.data_type = "RGBA"; s.l(f, x.inputs[0]); s.l(a, x.inputs[6]); s.l(b, x.inputs[7]); return x.outputs[2]
    def out(s, c):
        e = s.n("ShaderNodeEmission"); s.l(c, e.inputs[0]); o = s.n("ShaderNodeOutputMaterial"); s.l(e.outputs[0], o.inputs[0]); MATS[s.m.name] = s.m

def value(g, lit, edge=.35, ao=.55, dab=None, dabk=.16, aod=.9, base=.40, lk=.22, rk=.10):
    """one number for all: middle + light + worn edge - creases + strokes + a tone of its own"""
    e = g.mul(g.mul(g.edge, g.rng(g.noise(g.loc, 2.6, 2.), .3, .6, .35, 1.)), edge)
    a = g.mul(g.m_("SUBTRACT", 1., g.m_("POWER", g.ao(aod), 1.3)), -ao)
    v = g.add(base, g.mul(lit, lk), e, a, g.mul(g.m_("SUBTRACT", g.r[2], .5), rk * 2))
    if dab is not None: v = g.add(v, g.mul(g.m_("SUBTRACT", dab, .5), dabk * 2))
    return v

def wood(name, cols, warm):
    g = G(name); q = g.sc(g.loc, (.42, 3.4, 3.4))
    grain = g.noise(q, 1.5, 3., .55, .9)
    line = g.m_("ABSOLUTE", g.m_("SUBTRACT", g.m_("FRACT", g.mul(grain, 5.)), .5))      # ring lines
    crack = g.rng(line, 0.0, .13, 0., 1.)
    lit = g.light(crack, .55, .06)
    d = g.dabs(g.sc(g.loc, (.55, 2.6, 2.6)), 1.3)
    v = value(g, lit, .34, .5, d, .10)
    v = g.add(v, g.mul(g.m_("SUBTRACT", crack, 1.), .17), g.mul(g.m_("SUBTRACT", grain, .5), .35))
    c = g.ramp(v, cols); g.out(g.mix(g.mul(g.r[1], .35), c, g.ramp(v, warm)))
wood("wood", ["#32130D", "#642A18", "#96461F", "#BE652C", "#E08F48", "#FFC883"], ["#30170F", "#593020", "#85502C", "#AE713F", "#D39C5E", "#F7D197"])
wood("woodd", ["#1E0F10", "#3A1D18", "#5A2F20", "#77432A", "#9C6440", "#CE9A68"], ["#1E1011", "#352019", "#523325", "#6F4A31", "#94694A", "#C79C72"])

g = G("stone"); hs = g.noise(g.sc(g.loc, (1, 1, 1)), 1.1, 3., .5)
chip = g.dabs(g.sc(g.loc, (1, 1, 1.25)), 1.7)
lit = g.light(g.add(g.mul(chip, .8), hs), .5, .16)
v = value(g, lit, .34, .62, chip, .085, 1.0, .43, .23, .12)
pit = g.rng(g.noise(g.sc(g.loc, (1, 1, 1)), 4.2, 1.), .66, .74); v = g.add(v, g.mul(pit, -.10))
v = g.add(v, g.mul(g.rng(g.w[2], 0., .9), .06), -.03)
c = g.ramp(v, ["#57322C", "#8E5D48", "#BD8C68", "#DDB488", "#F2D5A6", "#FFF2CE"])
c2 = g.ramp(v, ["#4A3438", "#7C605A", "#A78A7A", "#CBB09A", "#E6D3B6", "#FFF6DE"])
c = g.mix(g.mul(g.r[1], .75), c, c2)
moss = g.mul(g.rng(g.noise(g.geo.outputs["Position"], 1.3, 3.), .56, .66), g.rng(g.nz[2], .2, .8))
g.out(g.mix(g.mul(moss, .55), c, g.ramp(v, ["#26361A", "#3F5A22", "#5E7F2A", "#83A238", "#AFC455", "#DCE488"])))

g = G("tile"); q = g.sc(g.loc, (3.2, .75, 1.)); st = g.noise(q, 1.5, 3., .6, .5)
lit = g.light(st, .35, .08); d = g.dabs(g.sc(g.loc, (1.5, .7, 1)), 1.6)
v = value(g, lit, .36, .62, d, .10, .55, .36, .16, .13)
v = g.add(v, g.mul(g.m_("SUBTRACT", st, .5), .34), g.mul(g.rng(g.p[1], 0., .55, 1., 0.), .17), g.mul(g.rng(g.p[1], .5, 1.), -.10))
c = g.ramp(v, ["#0B2440", "#0F4164", "#15688A", "#2292A8", "#5CC3C2", "#D2F5DF"])
g.out(g.mix(g.mul(g.r[1], .55), c, g.ramp(v, ["#141F4A", "#1B386F", "#235796", "#3479B4", "#63A8CE", "#C4E6EA"])))

g = G("enamel"); d = g.dabs(g.sc(g.loc, (1, 1, 1)), 1.6); v = value(g, g.light(g.noise(g.loc, 2.), .3, .1), .45, .35, d, .09, .4, .30, .16, .14)
g.out(g.ramp(v, ["#08203A", "#0C3A5C", "#12607F", "#1C8A9E", "#58BFC0", "#D2F5DF"]))

def metal(name, cols, bands=True, patina=None):
    """painted metal: light sky above, dark line at the horizon, warm bounce below, a bright streak on each diagonal"""
    g = G(name); w = g.noise(g.sc(g.loc, (1, 1, 1)), 1.4, 2.)
    dent = g.dabs(g.sc(g.loc, (1, 1, 1)), 1.5); lit = g.light(g.add(w, g.mul(dent, .5)), .22, .12)
    z = g.add(g.nz[2], g.mul(g.m_("SUBTRACT", w, .5), .35))
    sky = g.rng(z, .02, .55); low = g.rng(z, -.05, -.6)
    v = value(g, lit, .30, .60, dent, .08, .9, .34, .06, .05)
    v = g.add(v, g.mul(sky, .24), g.mul(low, .06))
    if bands:
        an = g.m_("ARCTAN2", g.nz[1], g.nz[0]); an = g.add(an, g.mul(g.m_("SUBTRACT", w, .5), .35))
        s = g.m_("COSINE", g.m_("MULTIPLY_ADD", an, 4., 2.2)); hor = g.m_("SQRT", g.m_("SUBTRACT", 1., g.m_("MINIMUM", g.mul(g.nz[2], g.nz[2]), 1.)))
        v = g.add(v, g.mul(g.mul(g.rng(s, .62, 1.), hor), .36), g.mul(g.mul(g.rng(s, -.1, -1.), hor), -.13))
    c = g.ramp(v, cols)
    if patina:
        k = g.mul(g.rng(g.ao(.5), .85, .35), g.rng(g.noise(g.loc, 1.7, 3.), .4, .6)); c = g.mix(g.mul(k, .45), c, srgb(patina))
    g.out(c)
BR = ["#4A1A0C", "#8C3F0E", "#C8761A", "#ECA62A", "#FFD257", "#FFF7C4"]
metal("brass", BR); metal("bell", BR, patina="#5E8F74")
metal("iron", ["#1E1B2A", "#3A3748", "#5B5A6B", "#7F8190", "#ABB0B8", "#E6E8E4"])

g = G("rope"); tw = g.m_("SINE", g.add(g.mul(g.p[0], 21.), g.mul(g.p[1], 2.)))
v = g.add(value(g, g.light(tw, .3, .05), 0, .5, None, 0, .5, .42, .16, .05), g.mul(tw, .15), g.mul(g.m_("SUBTRACT", g.noise(g.loc, 5.), .5), .2))
g.out(g.ramp(v, ["#4D2F1C", "#86603A", "#B98F5A", "#DDBB82", "#F3DDAE", "#FFF6DC"]))

def cloth(name, cols):
    g = G(name); q = g.dabs(g.sc(g.loc, (1.2, 1.2, 1.2)), 1.8); v = value(g, g.light(g.noise(g.loc, 1.5), .4, .15), .4, .5, q, .12, .5, .45, .2, .06)
    g.out(g.ramp(v, cols))
cloth("red", ["#4A0D18", "#86141F", "#B92626", "#DD4130", "#F47A50", "#FFC79A"])
cloth("cream", ["#6B4A3A", "#A98566", "#D3B48C", "#ECD6AE", "#FBEDCB", "#FFFBEA"])
g = G("leaf"); v = g.add(value(g, g.light(None), .4, .4, g.dabs(g.loc, 2.5), .1, .4, .3, .2, .1), g.mul(g.rng(g.p[2], 0., .9), .3))
g.out(g.ramp(v, ["#2F4A10", "#527A16", "#7BA31F", "#A3C52E", "#D0E04E", "#F4F6A4"]))
g = G("dark"); g.out(g.ramp(value(g, g.light(None), 0, .5, None, 0, 1., .4, .1, .05), ["#120A10", "#23141A", "#372025", "#4A2C2B", "#5E3B34", "#7A5142"]))
