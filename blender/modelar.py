"""Kiro - dragao oriental de raio, original. Gera .blend, .glb e a lista de pecas.
Uso: python modelar.py <pasta_saida>     (precisa do modulo bpy)
Frente = -Y, cima = +Z. 1 unidade = 1 stud."""
import bpy, bmesh, math, random, sys, json, os
from mathutils import Vector, Matrix
OUT = sys.argv[-1]
random.seed(11)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
V = Vector
def lerp(a, b, t): return a + (b - a) * t
def smooth(t): t = max(0, min(1, t)); return t * t * (3 - 2 * t)
def curve(keys, u):
    """interpolacao suave entre [(u, valor), ...]"""
    if u <= keys[0][0]: return keys[0][1]
    for (a, x), (b, y) in zip(keys, keys[1:]):
        if u <= b: return lerp(x, y, smooth((u - a) / (b - a)))
    return keys[-1][1]

# ---------- materiais ----------
MATS = {}
def mat(name, rgb, emit=0, rough=.35, metal=0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*rgb, 1)
        b.inputs["Emission Strength"].default_value = emit
    MATS[name] = m
mat("Pele", (.10, .30, .72), .22, rough=.4)
mat("Pele2", (.13, .17, .55), .25, rough=.4)
mat("Clara", (.62, .80, .95), .15, rough=.45)
mat("Marfim", (.92, .95, 1), rough=.35)
mat("Crina", (.16, .62, 1), 1.6)
mat("Raio", (.45, .88, 1), 5)
mat("Branco", (.85, .97, 1), 7)
mat("Olho", (1, .015, .02), 6)
mat("Escuro", (.012, .018, .05), rough=.6)
mat("Lingua", (.16, .12, .38), rough=.5)
mat("Destaque", (.22, .20, 1), 4)
mat("Rocha", (.13, .11, .15), rough=.9)
mat("Nuvem", (.07, .09, .15), rough=1)
mat("Brilho", (.35, .72, 1), 6)

# ---------- construcao ----------
class M:
    def __init__(s): s.bm = bmesh.new()
    def poly(s, vs):
        try: return s.bm.faces.new(vs)
        except ValueError: return None
    def loft(s, rings, cap=True, closed=True):
        R = [[s.bm.verts.new(p) for p in r] for r in rings]
        n = len(R[0])
        for a, b in zip(R, R[1:]):
            for i in range(n if closed else n - 1):
                j = (i + 1) % n; s.poly([a[i], a[j], b[j], b[i]])
        if cap: s.poly(R[0][::-1]); s.poly(R[-1])
    def panel(s, S, u0, u1, a0, a1, th, nu=3, na=3, lift=0, taper=.72, bico=0):
        """placa solida sobre a superficie S(u,a); borda de cima menor = chanfro.
        bico alonga o centro da borda traseira, dando forma de escama."""
        ctr = lambda u: sum((S(u, k * math.pi / 4) for k in range(8)), V()) / 8
        top, bot = [], []
        um, am = (u0 + u1) / 2, (a0 + a1) / 2
        for i in range(nu + 1):
            t, b = [], []
            for j in range(na + 1):
                fu, fa = i / nu, j / na
                u = lerp(u0, u1, fu) + bico * (1 - abs(2 * fa - 1)) * fu
                a = lerp(a0, a1, fa)
                p = S(u, a); n = (p - ctr(u)).normalized()
                q = S(lerp(um, u, taper), lerp(am, a, taper))
                nq = (q - ctr(lerp(um, u, taper))).normalized()
                b.append(s.bm.verts.new(p + n * (lift - th * .4)))
                t.append(s.bm.verts.new(q + nq * (lift + th)))
            top.append(t); bot.append(b)
        for i in range(nu):
            for j in range(na):
                s.poly([top[i][j], top[i][j+1], top[i+1][j+1], top[i+1][j]])
                s.poly([bot[i][j], bot[i+1][j], bot[i+1][j+1], bot[i][j+1]])
        edge = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(na)] + \
               [(i, na) for i in range(nu, 0, -1)] + [(0, j) for j in range(na, 0, -1)]
        for (i, j), (k, l) in zip(edge, edge[1:] + edge[:1]):
            s.poly([bot[i][j], bot[k][l], top[k][l], top[i][j]])
    def tube(s, pts, rad, n=5, flat=1.0, up=V((0, 0, 1))):
        rings = []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            x = d.cross(up); x = x.normalized() if x.length > .01 else V((1, 0, 0))
            y = x.cross(d).normalized(); r = rad(i / (len(pts) - 1))
            rings.append([p + x * math.cos(2*math.pi*k/n) * r * flat + y * math.sin(2*math.pi*k/n) * r for k in range(n)])
        s.loft(rings)
    def blade(s, pts, th):
        """lamina: contorno 2D convexo-ish em 3D + espessura com fio nas bordas"""
        c = sum(pts, V()) / len(pts)
        n = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
        E = [s.bm.verts.new(p) for p in pts]
        A = [s.bm.verts.new(c.lerp(p, .62) + n * th) for p in pts]
        B = [s.bm.verts.new(c.lerp(p, .62) - n * th) for p in pts]
        k = len(pts)
        for i in range(k):
            j = (i + 1) % k
            s.poly([E[i], E[j], A[j], A[i]]); s.poly([E[j], E[i], B[i], B[j]])
        s.poly(A); s.poly(B[::-1])
    def obj(s, name, material):
        bmesh.ops.remove_doubles(s.bm, verts=s.bm.verts, dist=1e-4)
        bmesh.ops.triangulate(s.bm, faces=s.bm.faces)
        bmesh.ops.recalc_face_normals(s.bm, faces=s.bm.faces)
        # origem no centro da caixa: e' assim que o Roblox posiciona MeshParts
        co = [v.co for v in s.bm.verts]
        lo = V([min(c[i] for c in co) for i in range(3)]); hi = V([max(c[i] for c in co) for i in range(3)])
        ctr = (lo + hi) / 2
        bmesh.ops.translate(s.bm, verts=s.bm.verts, vec=-ctr)
        me = bpy.data.meshes.new(name); s.bm.to_mesh(me); s.bm.free()
        me.materials.append(MATS[material])
        if material not in ("Rocha",):
            me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(42))
        o = bpy.data.objects.new(name, me); o.location = ctr
        scene.collection.objects.link(o); return o
def mirror(fn):
    for sx in (1, -1): fn(sx)
PI = math.pi


D = math.radians
def g(p, c, r): return math.exp(-((p - V(c)).length / r) ** 2)
def mecha(m, p, d, L, w, cai=.35, n=5, flat=.32, up=V((0, 0, 1))):
    """mecha de crina: chama achatada que nasce em p, segue d e curva para tras"""
    d = d.normalized(); pts = []
    for i in range(n + 1):
        t = i / n
        onda = math.sin(t * PI * 1.5) * L * .07
        pts.append(p + d * L * t + V((0, cai * L * t * t, 0)) + up * onda)
    m.tube(pts, lambda t: .03 + w * (math.sin(PI * min(1, .28 + t * .75)) ** .9 if t < .97 else 0), 4, flat=flat, up=up)
def zigue(m, S, u0, u1, a0, a1, n, r, amp, lift=.12):
    """veia de raio em zigue-zague colada na superficie S(u,a)"""
    pts = []
    for i in range(n + 1):
        t = i / n; a = lerp(a0, a1, t) + (0 if i in (0, n) else amp * (1 if i % 2 else -1) * random.uniform(.6, 1.2))
        p = S(lerp(u0, u1, t), a); q = S(lerp(u0, u1, t), a + PI)
        pts.append(p + (p - q).normalized() * lift)
    m.tube(pts, lambda t: r * (.75 + .5 * abs(math.sin(t * 7))), 4)

# =================== CABECA (focinho em y=-14, nuca em y=10) ===================
HL = 24
def skull(u, a):
    y = -14 + HL * u
    w = curve([(0, .25), (.015, 1.5), (.07, 2.75), (.16, 2.9), (.32, 2.5), (.50, 4.0), (.68, 5.5), (.84, 5.2), (1, 4.5)], u)
    top = curve([(0, .1), (.015, 1.1), (.07, 2.0), (.16, 2.1), (.33, 1.7), (.50, 3.7), (.64, 4.9), (.82, 5.0), (1, 4.5)], u)
    bot = curve([(0, .1), (.015, .6), (.35, .7), (.55, 1.0), (.70, 2.6), (.86, 4.4), (1, 4.5)], u)
    z = curve([(0, .1), (.3, .5), (.6, .6), (1, 0)], u)
    c, s = math.cos(a), math.sin(a); e = 2.35
    k = 1 / (abs(c) ** e + abs(s) ** e) ** (1 / e)
    p = V((c * k * w, y, z + s * k * (top if s > 0 else bot)))
    q = V((abs(p.x), p.y, p.z)); n = V((c, 0, s)); h = 0
    h += .95 * g(q, (1.7, -12.3, 2.0), 1.15)                       # narinas
    h -= .55 * g(q, (1.9, -13.4, 1.7), .6)
    for f in (0, .25, .5, .75, 1): h += .62 * g(q, (lerp(1.7, 5.4, f), lerp(-5.4, .4, f), lerp(3.0, 4.6, f)), 1.25)   # arcada
    h -= 1.05 * g(q, (3.5, -2.9, 1.9), 1.35)                       # orbita
    h += .9 * g(q, (4.9, -.6, -.4), 2.0)                           # maca do rosto
    h += .35 * g(q, (2.6, -9, .2), 1.4)                            # labio
    if s > .55: h += .20 * max(0, math.sin(u * 62)) * smooth((.42 - u) / .15) * smooth((u - .12) / .06)    # rugas do focinho
    r = p + n * h
    if u > .97: r = r
    return r
cab = M(); NU, NA = 44, 36
cab.loft([[skull(u, 2*PI*k/NA) for k in range(NA)] for u in [0, .006, .015, .03] + [i/NU for i in range(2, NU + 1)]])
veia = M(); cr, cr2, cl = M(), M(), M()     # veias neon, crina neon, crina azul, mechas claras
def lados(sx):
    A = lambda d: D(d) if sx > 0 else D(180 - d)
    zigue(veia, skull, .12, .46, A(58), A(66), 7, .10, .10); zigue(veia, skull, .60, .98, A(20), A(35), 7, .14, .12)
    zigue(veia, skull, .62, .98, A(-18), A(-30), 6, .12, .12); zigue(veia, skull, .30, .56, A(-4), A(-2), 5, .09, .08)
    # sobrancelha: tres mechas grossas
    for x, y, z, L, w in [(1.7, -6.0, 3.0, 6.2, .8), (3.0, -4.6, 3.7, 7.0, .95), (4.4, -2.6, 4.1, 7.4, .95)]:
        mecha(cl, V((sx*x, y, z)), V((sx*.75, .75, .62)), L, w, .25)
    # crina em leque da nuca as bochechas, em quatro fileiras
    for fila, (u, L, w, cone) in enumerate([(.66, 7.5, .95, .95), (.76, 9.5, 1.1, .80), (.87, 11.5, 1.2, .62), (.98, 13, 1.25, .48)]):
        angs = [-52, -30, -8, 14, 36, 58, 78] if fila else [-40, -18, 4, 40, 62, 80]
        for i, a in enumerate(angs):
            a += random.uniform(-7, 7) + fila * 5; p = skull(u, A(a)); n = V((math.cos(A(a)), 0, math.sin(A(a))))
            alvo = [cr2, cr, cl][(i + fila) % 3]
            mecha(alvo, p - n*.5, n * cone + V((0, 1, .05)), L * random.uniform(.8, 1.2), w, .25, up=n)
    # orelha em barbatana
    p = V((sx*5.3, 1.6, 2.2)); cr2.blade([p + V((0, -1.2, -.8)), p + V((sx*3.4, 2.6, .2)), p + V((sx*6.2, 6.4, 2.2)), p + V((sx*2.8, 4.2, 2.2)), p + V((0, 1.4, 1.2))], .3)
mirror(lados)
for i, L in enumerate([5, 7, 9, 11, 12, 12]):   # topete central
    mecha([cr, cl][i % 2], V((0, -3.0 + i*2.3, 4.3 + .1*i)), V((0, .75, 1 - i*.09)), L, 1.05, .35, up=V((1, 0, 0)))
# olhos vermelhos, amendoados, com sulco escuro e miolo claro
ol, om, esc = M(), M(), M()
def olhos(sx):
    c = V((sx*3.5, -3.5, 2.15)); n = V((sx*.76, -.60, .26)).normalized()
    t = (V((sx*.46, .74, .62))); t = (t - n * t.dot(n)).normalized(); b = n.cross(t); b = b if b.z > 0 else -b
    def am(k, o): return [c + n*o + (t*x + b*y) * k for x, y in [(-1.75, -.25), (-.7, .38), (.5, .55), (1.75, .42), (.7, -.42), (-.6, -.60)]]
    esc.blade(am(1.38, .10), .30); ol.blade(am(1.0, .42), .26); om.blade([c + n*.66 + (t*x + b*y) for x, y in [(-.42, 0), (0, .32), (.42, .05), (0, -.36)]], .14)
mirror(olhos)
def narina(sx):
    c = V((sx*1.75, -13.35, 1.75)); esc.blade([c + V((sx*x, y, z)) for x, y, z in [(-.55, -.25, -.15), (0, -.15, .5), (.65, .55, .35), (.35, .25, -.35)]], .28)
mirror(narina)
# nucleo eletrico na testa
nu = M(); o = V((0, -5.0, 4.1)); nu.blade([o + V((0, -1.7, -.9)), o + V((.75, 0, .1)), o + V((0, 1.7, 1.5)), o + V((-.75, 0, .1))], .55)
# dentes de cima
te = M()
def presas(sx):
    for u, L in [(.03, 1.3), (.085, 3.3), (.15, 1.5), (.21, 1.7), (.27, 1.4), (.33, 2.2), (.39, 1.3), (.45, 1.5), (.51, 1.0)]:
        p = skull(u, D(-32) if sx > 0 else D(212))
        te.tube([p + V((0, 0, .5)), p + V((sx*.18, -.05, -L*.45)), p + V((0, .45, -L))], lambda t, L=L: .05 + (.16 + L*.12) * (1 - t) ** .8, 6)
mirror(presas)
# ceu da boca
bo = M(); bo.loft([[V((x * w, y, z)) for x, z in [(-1, -.35), (1, -.35), (.8, -.75), (-.8, -.75)]] for y, w in [(-12.8, 1.4), (-10, 2.0), (-6, 2.1), (-2, 3.0), (3.5, 3.6)]])
# bigodes longos em S
bi = M()
def bigode(sx):
    P = [(2.4, -12.4, 1.0), (4.6, -14.2, 1.6), (7.6, -14.0, .4), (10.2, -11.2, -2.2), (11.2, -6.6, -4.0), (10.6, -1.6, -3.4), (11.6, 3.6, -1.0), (14.2, 8.0, .6), (15.4, 13.0, -.6)]
    P = [V((sx*x, y, z)) for x, y, z in P]; pts = []
    for i in range(len(P) - 1):
        a, b, c, d = P[max(i-1, 0)], P[i], P[i+1], P[min(i+2, len(P)-1)]
        for q in range(5):
            t = q/5; pts.append((b*2 + (c-a)*t + (a*2 - b*5 + c*4 - d)*t*t + (b*3 - a - c*3 + d)*t**3) * .5)
    bi.tube(pts + [P[-1]], lambda t: .05 + .34 * (1 - t) ** .7, 5)
mirror(bigode)
# =================== GALHADA em forma de raio ===================
ch, cv = M(), M()
def chifres(sx):
    P = [V((sx*x, y, z)) for x, y, z in [(2.7, .6, 4.2), (4.2, 3.0, 8.0), (3.9, 4.6, 9.4), (6.4, 7.4, 13.8), (5.9, 9.2, 15.2), (8.2, 12.8, 21.0)]]
    seg = []
    for a, b in zip(P, P[1:]): seg += [a, a.lerp(b, .5)]
    seg.append(P[-1]); ch.tube(seg, lambda t: .06 + 1.05 * (1 - t) ** .8, 7)
    for i, d, L in [(2, V((sx*1, .5, .75)), 5.2), (4, V((sx*.9, -.1, .9)), 4.6), (3, V((-sx*.1, 1, .45)), 4.2)]:
        d = d.normalized(); ch.tube([P[i], P[i] + d*L*.5 + V((0, .5, -.2)), P[i] + d*L + V((0, 0, .7))], lambda t: .05 + .62 * (1 - t), 6)
    cv.tube([p + V((sx*.25, -.95, .1)) * (1 - i/len(seg)) for i, p in enumerate(seg)], lambda t: .04 + .2 * (1 - t), 4)
mirror(chifres)
# =================== MANDIBULA ===================
def maxila(u, a):
    y = 4.5 - 17 * u
    w = curve([(0, 4.3), (.3, 3.7), (.7, 2.3), (.9, 2.1), (.98, 1.2), (1, .2)], u); h = curve([(0, 1.7), (.4, 1.25), (.85, 1.1), (.98, .6), (1, .1)], u)
    z = curve([(0, -2.6), (.4, -3.5), (1, -3.1)], u); c, s = math.cos(a), math.sin(a)
    k = 1 / (abs(c) ** 2.6 + abs(s) ** 2.6) ** (1 / 2.6)
    return V((c*k*w, y, z + s*k*h * (.55 if s > 0 else 1.1)))
mj, mt, mb, ml = M(), M(), M(), M()
mj.loft([[maxila(u, 2*PI*k/24) for k in range(24)] for u in [i/22 for i in range(22)] + [.975, .99, 1]])
# lingua
ml.tube([V((0, y, z)) for y, z in [(2.5, -2.4), (-1.5, -2.4), (-5.5, -2.0), (-8.8, -1.9), (-10.8, -1.2)]], lambda t: 1.35 * (1 - t) ** .5 * .8 + .1, 8, flat=1.35)
def md(sx):
    for u, L in [(.955, 1.2), (.89, 2.7), (.80, 1.3), (.72, 1.5), (.64, 1.2), (.56, 1.7), (.48, 1.1), (.40, 1.2)]:
        p = maxila(u, D(38) if sx > 0 else D(142))
        mt.tube([p - V((0, 0, .4)), p + V((sx*.12, 0, L*.5)), p + V((0, .4, L))], lambda t, L=L: .05 + (.15 + L*.12) * (1 - t) ** .8, 6)
    for u, a, L in [(.97, -75, 4.6), (.88, -62, 5.4), (.80, -58, 4.2), (.22, -34, 7), (.10, -22, 8.5), (.03, -8, 9)]:
        p = maxila(u, D(a) if sx > 0 else D(180 - a)); mecha(mb, p, V((sx*.45, .75 + 1.6*(u < .4), -1)), L, .75, .35, up=V((sx, 0, 0)))
mirror(md)
mecha(mb, maxila(.93, -PI/2), V((0, .3, -1)), 6.4, .85, .3, up=V((1, 0, 0)))
N1 = "Cabeca_"
cab.obj("Cabeca_Pele", "Pele"); veia.obj("Cabeca_Veias", "Raio"); cr.obj("Cabeca_Crina", "Crina"); cr2.obj("Cabeca_Crina2", "Pele2"); cl.obj("Cabeca_Mechas", "Clara")
ol.obj("Olhos", "Olho"); om.obj("Olhos_Miolo", "Branco"); esc.obj("Olhos_Sulco", "Escuro"); nu.obj("Nucleo", "Branco"); te.obj("Dentes", "Marfim")
bo.obj("Boca", "Escuro"); bi.obj("Bigodes", "Crina"); ch.obj("Chifres", "Clara"); cv.obj("Chifres_Veias", "Raio")
mj.obj("Mandibula_Pele", "Pele"); mt.obj("Mandibula_Dentes", "Marfim"); mb.obj("Mandibula_Barba", "Crina"); ml.obj("Mandibula_Lingua", "Lingua")

# =================== SEGMENTO DO CORPO (passo 5, encaixa no seguinte) ===================
SY, SL = 26, 5.0
def body(u, a):
    r = 4.35 + .34 * smooth(u)                      # a borda de tras cobre a frente do proximo
    c, s = math.cos(a), math.sin(a)
    return V((c * r, SY + SL * (u - .5), s * r * (1.06 if s > 0 else .96)))
sp, sv, sc, sm, sr = M(), M(), M(), M(), M()
sp.loft([[body(u, 2*PI*k/28) for k in range(28)] for u in (-.16, .1, .4, .7, .95, 1.16)])
sv.panel(body, -.05, .98, D(222), D(318), .34, nu=2, na=8, taper=.90, bico=.14)       # placa do ventre
def esc_lado(sx):
    A = lambda d: D(d) if sx > 0 else D(180 - d)
    for lo, hi in [(-32, -8), (-6, 18), (20, 44)]:                                    # escamas
        a, b = sorted((A(lo), A(hi))); sm.panel(body, .02, .70, a, b, .16, nu=2, na=2, taper=.86, bico=.36)
    mecha(sc, V((sx*1.2, SY - 1.6, 4.2)), V((sx*.42, .75, .75)), 5.4, .72, .3, up=V((sx, 0, 0)))
mirror(esc_lado)
mecha(sc, V((0, SY - 1.8, 4.1)), V((0, .62, 1)), 7.6, 1.0, .35, up=V((1, 0, 0)))
for a in (62, 172, -30): zigue(sr, body, 0, 1, D(a), D(a), 4, .15, .20, .22)            # emendam de um segmento no outro
sp.obj("Segmento_Pele", "Pele"); sm.obj("Segmento_Escamas", "Pele2"); sv.obj("Segmento_Ventre", "Clara"); sc.obj("Segmento_Crina", "Crina"); sr.obj("Segmento_Veias", "Raio")
# =================== CAUDA com pincel de chamas ===================
TY = 36; cp, cc, cd = M(), M(), M()
def tail(u, a): r = lerp(4.35, .8, u ** .85); return V((math.cos(a)*r, TY + 18*u, math.sin(a)*r))
cp.loft([[tail(i/10, 2*PI*k/20) for k in range(20)] for i in range(11)])
for i in range(4): mecha(cc, V((0, TY + 1 + i*4, 4 - i*.85)), V((0, .7, 1)), 7 - i*.6, .9, .35, up=V((1, 0, 0)))
for i in range(22):
    a = i * 2.399; n = V((math.cos(a), 0, math.sin(a))); L = random.uniform(11, 22)
    mecha([cc, cd][i % 2], V((0, TY + random.uniform(12, 17), 0)) + n*.6, n * random.uniform(.12, .5) + V((0, 1, 0)), L, 1.15, .1, n=6, up=n)
cp.obj("Cauda_Pele", "Pele"); cc.obj("Cauda_Crina", "Crina"); cd.obj("Cauda_Mechas", "Clara")

# =================== MALHAS DE VFX (longe da criatura no arquivo) ===================
X = 60
def vfx(): return M()
# estrela de impacto: espinhos em esfera de Fibonacci
b = vfx(); N = 64; o = V((X, 0, 0))
for i in range(N):
    z = 1 - 2*(i+.5)/N; a = i * PI * (3 - 5 ** .5); r = math.sqrt(1 - z*z); d = V((r*math.cos(a), r*math.sin(a), z))
    b.tube([o + d*2, o + d*random.choice([6, 7, 9, 10])], lambda t: .06 + 1.5 * (1 - t), 4)
b.obj("VFX_Explosao", "Brilho")
# anel de choque: crista recortada como chama
b = vfx(); o = V((X, 40, 0)); n = 72; rings = []
for r, h in [(8.9, 0), (9.45, .6), (10, 0), (9.45, -.2)]:
    rings.append([o + V((math.cos(2*PI*k/n), math.sin(2*PI*k/n), 0)) * (r + ([0, .25, 1.5, .1, .6, .2, .9, 0][k % 8] if r == 8.9 else 0) * -1) + V((0, 0, h)) for k in range(n)])
b.loft(rings + [rings[0]], cap=False); b.obj("VFX_Anel", "Brilho")
# espiral: 4 fitas subindo em coluna
b = vfx(); o = V((X, 80, 0))
for q in range(4):
    P = [o + V((math.cos(q*PI/2 + t*5.2), math.sin(q*PI/2 + t*5.2), 0)) * lerp(9.5, 5.0, t) + V((0, 0, 24*t)) for t in [i/28 for i in range(29)]]
    b.tube(P, lambda t: .03 + .42 * math.sin(PI * min(1, t*1.02)), 4, flat=.4)
b.obj("VFX_Espiral", "Destaque")
# rachaduras brilhantes no chao
b = vfx(); o = V((X, 120, 0))
def crack(p, ang, L, w):
    pts = [p]
    for i in range(6): ang += random.uniform(-.5, .5); pts.append(pts[-1] + V((math.cos(ang), math.sin(ang), 0)) * L/6)
    b.tube(pts, lambda t: .03 + w*(1-t), 4)
    return pts, ang
for k in range(11):
    p, a = crack(o, 2*PI*k/11 + random.uniform(-.15, .15), random.uniform(15, 21), .55)
    crack(p[3], a + random.choice([-.8, .8]), 7, .3)
b.obj("VFX_Rachadura", "Brilho")
# cratera: lascas de rocha erguidas
b = vfx(); o = V((X, 175, 0))
for ring, (R, cnt, H) in enumerate([(11, 15, 4.0), (15.5, 19, 6.5)]):
    for k in range(cnt):
        a = 2*PI*(k + ring*.5)/cnt + random.uniform(-.06, .06); d = V((math.cos(a), math.sin(a), 0)); t = V((-d.y, d.x, 0)); h = H*random.uniform(.6, 1.2); w = random.uniform(1.6, 2.6)
        p = o + d*R; q = p + d*h*.65 + V((0, 0, h)); tw = random.uniform(-.8, .8)
        b.loft([[p - d*1.8 - t*w - V((0,0,1)), p + d*1.8 - t*w*.9 - V((0,0,1)), p + d*1.9 + t*w - V((0,0,1)), p - d*1.6 + t*w*.9 - V((0,0,1))],
                [q - d*.5 - t*w*.5 + t*tw, q + d*.4 - t*w*.4 + t*tw, q + d*.5 + t*w*.4 + t*tw, q - d*.4 + t*w*.5 + t*tw]])
b.obj("VFX_Cratera", "Rocha")
def lump(o, r, j, sub, sq=1):
    m = bmesh.new(); bmesh.ops.create_icosphere(m, subdivisions=sub, radius=1)
    for v in m.verts: v.co = o + V((v.co.x, v.co.y, v.co.z*sq)) * r * random.uniform(1-j, 1+j)
    return m
b = vfx(); b.bm = lump(V((X, 215, 0)), 2, .28, 1); b.obj("VFX_Rocha", "Rocha")
# nuvem: varios gomos numa malha so
b = vfx(); o = V((X, 250, 0)); tmp = bpy.data.meshes.new("tmp")
for k in range(16):
    a = k*2.4; m = lump(o + V((math.cos(a)*k*.95, math.sin(a)*k*.7, random.uniform(-1.6, 1.6))), random.uniform(2.6, 5.6)*(1-.02*k), .10, 2, .55)
    m.to_mesh(tmp); m.free(); b.bm.from_mesh(tmp)
b.obj("VFX_Nuvem", "Nuvem")

# ---------- saida ----------
bpy.context.view_layer.update()
info = {}; tot = 0
for o in scene.objects:
    n = len(o.data.polygons); tot += n
    info[o.name] = dict(tris=n, pos=list(o.location), size=list(o.dimensions), mat=o.data.materials[0].name)
    print(f"{o.name:26s} {n:6d} tris  {[round(x,1) for x in o.dimensions]}")
    assert n < 20000, o.name
print("TOTAL", tot)
json.dump(info, open(os.path.join(OUT, "pecas.json"), "w"), indent=1)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "Kiro_Kit.glb"), export_format='GLB', export_yup=True, export_apply=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "Kiro.blend"))
