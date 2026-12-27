"""Procura defeitos no mapa pronto, olhando de todos os lugares onde da para pisar:

  avesso     parede vista pelas costas, que no jogo fica invisivel
  vazio      buraco abaixo do horizonte, onde deveria haver chao
  briga      duas faces no mesmo plano, que piscam uma por cima da outra
  dentro     casas do fundo que se atravessam
  fantasma   parede desenhada sem colisao
  invisivel  colisao sem nada desenhado
  solto      objeto no ar, sem encostar em nada

    blender -b --factory-startup --python conferir_mapa.py [-- outro.glb]
"""
import collections, math, os, random, sys
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "viela--beco-32")
extra = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=extra[0] if extra else os.path.join(RAIZ, "mapas/beco/beco.glb"))
random.seed(1)
DOIS_LADOS = {"folhas", "camisa", "alambrado"}
FINOS = DOIS_LADOS | {"liso", "metal"}  # fios, varais, antenas: sem colisao de proposito
gd = lambda v: Vector((v.x, v.z, -v.y))
vis, col, nasce = [], [], []   # (a, b, c, material, objeto)
for o in bpy.data.objects:
    n = o.name
    if o.type == "EMPTY" and n.startswith(("Nasce_", "Bot_", "Refem_")):
        nasce.append(gd(o.matrix_world.translation))
    if o.type != "MESH": continue
    destino = col if "colonly" in n else vis
    me = o.data; me.calc_loop_triangles()
    P = [gd(o.matrix_world @ v.co) for v in me.vertices]
    if n.split("-")[-1].startswith("colonly"):
        col += [(*[P[i] for i in t.vertices], "", n) for t in me.loop_triangles]; continue
    if destino is col:   # o jogo usa o casco convexo dos pontos
        import bmesh
        bm = bmesh.new()
        for p in P: bm.verts.new(p)
        r = bmesh.ops.convex_hull(bm, input=bm.verts)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        for f in bm.faces: col.append((*[v.co.copy() for v in f.verts], "", n))
        bm.free(); continue
    for t in me.loop_triangles:
        m = me.materials[t.material_index].name.split(".")[0]
        vis.append((*[P[i] for i in t.vertices], m, n))
arv = lambda L: BVHTree.FromPolygons([p for t in L for p in t[:3]], [(i * 3, i * 3 + 1, i * 3 + 2) for i in range(len(L))])
V, C = arv(vis), arv(col)
normal = lambda t: (t[1] - t[0]).cross(t[2] - t[0]).normalized()
NV = [normal(t) for t in vis]
CIMA = Vector((0, 1, 0))

# ------------------------------------------------ lugares onde da para chegar, andando, pulando ou caindo
PASSO, PULO = .5, 1.25
def cabe(p):
    """Um corpo de 0,28 m de raio fica em pe aqui, fora das paredes?"""
    t, n, i, d = C.ray_cast(p + CIMA * .06, CIMA, 60)
    if t is not None and (d < 1.64 or n.y > 0): return False
    return all(C.find_nearest(p + CIMA * h, .28)[0] is None for h in (.7, 1.1, 1.5))
def pisos(x, z):
    r, y = [], 40.0
    while True:
        p, n, i, d = C.ray_cast(Vector((x, y, z)), -CIMA)
        if p is None: return r
        if n.y > .7 and cabe(p): r.append(p.y)
        y = p.y - .02
cache = {}
def em(i, k):
    if (i, k) not in cache: cache[i, k] = pisos(i * PASSO, k * PASSO)
    return cache[i, k]
fila, visto = collections.deque(), set()
for p in nasce:
    i, k = round(p.x / PASSO), round(p.z / PASSO)
    for y in em(i, k):
        if abs(y - p.y) < .4: fila.append((i, k, y)); visto.add((i, k, round(y * 4)))
while fila:
    i, k, y = fila.popleft()
    for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        for h in em(i + a, k + b):
            c = (i + a, k + b, round(h * 4))
            if c in visto or h - y > PULO: continue
            alto = max(y, h) + 1.0
            o = Vector((i * PASSO, alto, k * PASSO))
            if C.ray_cast(o, Vector((a, 0, b)), PASSO)[0] is not None: continue
            visto.add(c); fila.append((i + a, k + b, h))
olhos = [Vector((i * PASSO, y / 4 + 1.62, k * PASSO)) for i, k, y in sorted(visto)]
print("LUGARES", len(olhos), "x %.0f..%.0f z %.0f..%.0f" % (min(o.x for o in olhos), max(o.x for o in olhos), min(o.z for o in olhos), max(o.z for o in olhos)))
fora = [o for o in olhos if o.y < -1]
if fora: print("FALHA queda para fora do mapa perto de", fora[0])

achados = {k: collections.Counter() for k in ("avesso", "vazio", "briga", "dentro", "fantasma", "invisivel", "solto")}
exemplo = {}
def anota(tipo, p, texto, olho=None):
    ch = (round(p.x / 2) * 2, round(p.y / 2) * 2, round(p.z / 2) * 2, texto)
    achados[tipo][ch] += 1; exemplo.setdefault((tipo, ch), (p.copy(), olho))
dirs = []
for i in range(420):
    y = 1 - 2 * (i + .5) / 420; a = i * 2.399963; r = math.sqrt(1 - y * y)
    dirs.append(Vector((r * math.cos(a), y, r * math.sin(a))))
amostra = random.sample(olhos, min(700, len(olhos)))
def ver(o, d, alcance=400):
    """Primeira face; atravessa folhas, que tem furos."""
    andou = 0
    while True:
        p, n, i, t = V.ray_cast(o, d, alcance - andou)
        if p is None or vis[i][3] not in DOIS_LADOS: return p, i, (t or 0) + andou
        o = p + d * 5e-4; andou += t + 5e-4
for o in amostra:
    for d in dirs:
        p, i, t = ver(o, d)
        if p is None:
            if d.y < -.02: anota("vazio", o, "", o)
        elif NV[i].dot(d) > .02:
            # telha, fio e varal sao duas faces no mesmo lugar, uma para cada lado
            if not any(NV[j].dot(NV[i]) < -.99 for q, m, j, u in V.find_nearest_range(p, .03)): anota("avesso", p, vis[i][3] + " " + vis[i][4], o)
    for h in (1.1, .7, .2):
        q = o - CIMA * h
        for k in range(16):
            a = k * math.pi / 8 + .1; d = Vector((math.cos(a), 0, math.sin(a)))
            p, i, t = ver(q, d, 2.5); c, n, j, u = C.ray_cast(q, d, 2.5)
            t = t if p else 9; u = u if c else 9
            if t < u - .3 and h > .3 and vis[i][3] not in FINOS and NV[i].y < .5 and C.find_nearest(p, .25)[0] is None: anota("fantasma", p, vis[i][3], o)
            if u < t - .5 and V.find_nearest(c, .25)[0] is None: anota("invisivel", c, col[j][4].split("_")[0], o)

# ------------------------------------------------ faces no mesmo plano, com area em comum, vistas de algum lugar
grade = collections.defaultdict(list)
def corta(poli, a, b, n):
    s = [(p - a).dot(n.cross(b - a)) for p in poli]; r = []
    for i in range(len(poli)):
        j = (i + 1) % len(poli)
        if s[i] >= 0: r.append(poli[i])
        if (s[i] > 0) != (s[j] > 0) and s[i] != s[j]: r.append(poli[i].lerp(poli[j], s[i] / (s[i] - s[j])))
    return r
for i, t in enumerate(vis):
    a = [min(p[k] for p in t[:3]) for k in range(3)]; b = [max(p[k] for p in t[:3]) for k in range(3)]
    for x in range(int(a[0] // 3), int(b[0] // 3) + 1):
        for y in range(int(a[1] // 3), int(b[1] // 3) + 1):
            for z in range(int(a[2] // 3), int(b[2] // 3) + 1): grade[x, y, z].append(i)
pares = set()
for L in grade.values():
    for a in range(len(L)):
        n, t = NV[L[a]], vis[L[a]]
        if t[3] in DOIS_LADOS: continue
        for b in L[a + 1:]:
            if n.dot(NV[b]) > .999 and abs((vis[b][0] - t[0]).dot(n)) < .012 and vis[b][3] not in DOIS_LADOS: pares.add((L[a], b))
for a, b in pares:
    t, u, n = vis[a], vis[b], NV[a]
    poli = list(u[:3])
    for k in range(3):
        if len(poli) > 2: poli = corta(poli, t[k], t[(k + 1) % 3], n)
    if len(poli) < 3: continue
    area = sum((poli[k] - poli[0]).cross(poli[k + 1] - poli[0]).length for k in range(1, len(poli) - 1)) / 2
    if area < .01: continue
    m = sum(poli, Vector()) / len(poli) + n * .02
    for o in sorted(random.sample(olhos, min(160, len(olhos))), key=lambda o: (o - m).length):
        d = m - o
        if d.dot(n) < 0 and V.ray_cast(o, d.normalized(), d.length - .02)[0] is None:
            anota("briga", m, "+".join(sorted((t[3], u[3]))), o); break

# ------------------------------------------------ casas do fundo: uma ponta de uma dentro da outra
casas = collections.defaultdict(list)
fundo = [t for t in vis if t[4].startswith("Fundo") and t[3] == "fachada"]
if fundo:
    pai = list(range(len(fundo)))
    def raiz(i):
        while pai[i] != i: pai[i] = pai[pai[i]]; i = pai[i]
        return i
    dono = {}
    for i, t in enumerate(fundo):
        for p in t[:3]:
            c = tuple(round(k, 2) for k in p); j = dono.setdefault(c, i); pai[raiz(i)] = raiz(j)
    for i, t in enumerate(fundo): casas[raiz(i)] += t[:3]
    cx = [tuple(f(p[k] for p in L) for k in (0, 2) for f in (min, max)) for L in casas.values()]
    for i in range(len(cx)):
        for j in range(i):
            a, b = cx[i], cx[j]
            if min(a[1], b[1]) - max(a[0], b[0]) > .05 and min(a[3], b[3]) - max(a[2], b[2]) > .05:
                anota("dentro", Vector((a[0], 0, a[2])), "")
# ------------------------------------------------ pecas que nao tocam em nada que chegue ao chao
perto_ = [i for i, t in enumerate(vis) if not t[4].startswith("Fundo")]
grupo = {i: i for i in perto_}
def chefe(i):
    while grupo[i] != i: grupo[i] = grupo[grupo[i]]; i = grupo[i]
    return i
for i in perto_:
    t = vis[i]
    for p in (*t[:3], (t[0] + t[1]) / 2, (t[1] + t[2]) / 2, (t[2] + t[0]) / 2):
        for q, m, j, d in V.find_nearest_range(p, .075):
            if j in grupo: grupo[chefe(i)] = chefe(j)
for i, j in V.overlap(V):
    if i in grupo and j in grupo: grupo[chefe(i)] = chefe(j)
juntos = collections.defaultdict(list)
for i in perto_: juntos[chefe(i)].append(i)
chao = max(juntos.values(), key=len)
for L in juntos.values():
    if L is not chao: anota("solto", vis[L[0]][0], vis[L[0]][3])
total = 0
for tipo, c in achados.items():
    for ch in [k for k, n in c.items() if n < 3 and tipo in ("avesso", "vazio")]: del c[ch]   # 1 ou 2 raios em 290 mil: fresta de arredondamento
    print("%-9s %d lugares" % (tipo, len(c))); total += len(c)
    for ch, n in c.most_common(int(os.environ.get("MOSTRAR", 14))):
        p, o = exemplo[tipo, ch]
        print("    %4dx (%.2f, %.2f, %.2f) %s%s" % (n, *p, ch[3], "  visto de (%.1f, %.1f, %.1f)" % tuple(o) if o else ""))
print("RESULTADO:", "tudo certo" if total == 0 and not fora else "%d achados" % total)
