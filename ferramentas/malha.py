"""Construtor de malhas low poly em coordenadas do Godot: x leste, y cima, z sul, em metros."""
import contextlib, math, os
import bpy

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "viela--beco-32")


class Torto:
    """Entorta a planta do mapa: cada ponto anda um pouco em x e z, e a altura nao muda.

    O desvio e guardado em nos a cada PASSO metros e interpolado entre eles. Linhas retas ao longo de
    x ou z continuam retas dentro de cada quadrado, entao paredes, portas e colisoes, cortadas nos
    mesmos nos, seguem encostadas uma na outra."""
    PASSO = 2.0

    def __init__(self, desvio, x0, x1, z0, z1):
        P = self.PASSO
        self.x0, self.z0 = x0, z0
        self.nx, self.nz = round((x1 - x0) / P) + 1, round((z1 - z0) / P) + 1
        self.nos = [[desvio(x0 + i * P, z0 + k * P) for i in range(self.nx)] for k in range(self.nz)]
        self.solto = None  # (centro, centro torto, giro) de um objeto que vai inteiro, sem entortar

    def campo(self, x, z):
        a = min(max((x - self.x0) / self.PASSO, 0), self.nx - 1); b = min(max((z - self.z0) / self.PASSO, 0), self.nz - 1)
        i, k = min(int(a), self.nx - 2), min(int(b), self.nz - 2); a -= i; b -= k
        n = self.nos
        return tuple((n[k][i][e] * (1 - a) + n[k][i + 1][e] * a) * (1 - b) + (n[k + 1][i][e] * (1 - a) + n[k + 1][i + 1][e] * a) * b
                     for e in (0, 1))

    def ponto(self, p):
        if self.solto:
            (cx, cz), (wx, wz), g = self.solto
            dx, dz, c, s = p[0] - cx, p[2] - cz, math.cos(g), math.sin(g)
            return (wx + dx * c + dz * s, p[1], wz - dx * s + dz * c)
        d = self.campo(p[0], p[2])
        return (p[0] + d[0], p[1], p[2] + d[1])

    def giro(self, x, z, eixo="x"):
        """Quanto uma parede ao longo do eixo girou neste lugar, em radianos."""
        if self.solto: return self.solto[2]
        e = .05
        a, b = ((x - e, 0, z), (x + e, 0, z)) if eixo == "x" else ((x, 0, z - e), (x, 0, z + e))
        a, b = self.ponto(a), self.ponto(b)
        dx, dz = b[0] - a[0], b[2] - a[2]
        return math.atan2(-dz, dx) if eixo == "x" else math.atan2(dx, dz)

    def cortes(self, a, b, eixo):
        """Nos entre a e b, como fracao do caminho."""
        ini, P = (self.x0 if eixo == 0 else self.z0), self.PASSO
        lo, hi = min(a, b), max(a, b)
        k = math.floor((lo - ini) / P) + 1
        r = []
        while ini + k * P < hi - 1e-6:
            r.append((ini + k * P - a) / (b - a)); k += 1
        return sorted(r)


torto = None  # o mapa troca por um Torto; os modelos ficam retos


@contextlib.contextmanager
def inteiro(x, z, eixo="x"):
    """Tudo o que for feito aqui dentro muda de lugar e gira junto, sem entortar.
    eixo: acompanha as paredes ao longo de x ou de z, que na curva giram para lados diferentes."""
    if torto is None or torto.solto:
        yield; return
    c = torto.ponto((x, 0, z))
    g = torto.giro(x, z, eixo)
    torto.solto = ((x, z), (c[0], c[2]), g)
    try: yield
    finally: torto.solto = None


def limpar():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def bl(p):
    return (p[0], -p[2], p[1])


# Lugar de cada planta na textura folhas.png, em pixels: x, y, largura, altura. Igual ao de gerar_texturas.py
FOLHAS = {"copa": (0, 0, 64, 64), "moita": (64, 0, 64, 48), "mato": (64, 48, 48, 32), "trepadeira": (0, 64, 32, 64), "bananeira": (32, 64, 16, 64)}


class Malha:
    """Junta faces e vira um objeto do Blender. Cada face: material, 4 ou 3 pontos, UVs e tinta."""
    def __init__(self, reta=False):
        self.faces = []
        self.reta = reta   # fica fora do entortamento do mapa
        self.pontas = []   # pontas dos fios, para conferir se estao presas em algo
        self.fios = set()  # faces que sao fio

    def face(self, mat, pts, uvs, tinta=(1, 1, 1)):
        if mat in FOLHAS:
            x, y, w, h = FOLHAS[mat]; mat = "folhas"
            uvs = [((x + .5 + u * (w - 1)) / 128, 1 - (y + .5 + (1 - v) * (h - 1)) / 128) for u, v in uvs]
        if torto and not self.reta:
            pts = [torto.ponto(p) for p in pts]
        self.faces.append((mat, pts, uvs, tinta))

    def _partes(self, v, o, celula):
        """Fracoes onde cortar um lado: nos nos do entortamento e, entre eles, a cada celula."""
        L = math.dist((0, 0, 0), v)
        marcos = [0.0, 1.0]
        if torto and not self.reta and not torto.solto and (abs(v[0]) > 1e-6) != (abs(v[2]) > 1e-6):
            e = 0 if abs(v[0]) > 1e-6 else 2
            marcos = [0.0, *torto.cortes(o[e], o[e] + v[e], e), 1.0]
        r = [0.0]
        for a, b in zip(marcos, marcos[1:]):
            n = max(1, round(L * (b - a) / celula))
            r += [a + (b - a) * (i + 1) / n for i in range(n)]
        return r

    def quad(self, mat, o, u, v, tinta=(1, 1, 1), celula=1.0, uv=None):
        """Retangulo a partir da origem o. A frente e o lado de u x v.
        uv=None repete a textura a cada 2 m; uv=(u0,v0,u1,v1) estica uma imagem inteira."""
        lu, lv = math.dist((0, 0, 0), u), math.dist((0, 0, 0), v)
        U, W = self._partes(u, o, celula), self._partes(v, o, celula)
        if uv is None:
            eixo = max(range(3), key=lambda i: abs(u[i]))
            eixo_v = max(range(3), key=lambda i: abs(v[i]))
            u0, v0 = o[eixo] / 2, o[eixo_v] / 2
            su = math.copysign(1, u[eixo]); sv = math.copysign(1, v[eixo_v])
            uv = (u0, v0, u0 + su * lu / 2, v0 + sv * lv / 2)
        for u0, u1 in zip(U, U[1:]):
            for v0, v1 in zip(W, W[1:]):
                pts, uvs = [], []
                for a, b in ((u0, v0), (u1, v0), (u1, v1), (u0, v1)):
                    pts.append(tuple(o[k] + u[k] * a + v[k] * b for k in range(3)))
                    uvs.append((uv[0] + (uv[2] - uv[0]) * a, uv[1] + (uv[3] - uv[1]) * b))
                self.face(mat, pts, uvs, tinta)

    def caixa(self, mat, x0, x1, y0, y1, z0, z1, tinta=(1, 1, 1), faces="NSLOCB", celula=1.0, uv=None, topo=None):
        """faces: N -z, S +z, L +x, O -x, C cima, B baixo. topo troca o material de cima."""
        X, Y, Z = x1 - x0, y1 - y0, z1 - z0
        q = lambda m, o, u, v: self.quad(m, o, u, v, tinta if m == mat else (1, 1, 1), celula, uv)
        if "S" in faces: q(mat, (x0, y0, z1), (X, 0, 0), (0, Y, 0))
        if "N" in faces: q(mat, (x1, y0, z0), (-X, 0, 0), (0, Y, 0))
        if "L" in faces: q(mat, (x1, y0, z1), (0, 0, -Z), (0, Y, 0))
        if "O" in faces: q(mat, (x0, y0, z0), (0, 0, Z), (0, Y, 0))
        if "C" in faces: q(topo or mat, (x0, y1, z1), (X, 0, 0), (0, 0, -Z))
        if "B" in faces: q(mat, (x0, y0, z0), (X, 0, 0), (0, 0, Z))

    def cilindro(self, mat, x, z, y0, y1, r, tinta=(1, 1, 1), lados=8, r1=None, tampa=True):
        r1 = r if r1 is None else r1
        p = lambda i, raio, y: (x + raio * math.cos(2 * math.pi * i / lados), y, z - raio * math.sin(2 * math.pi * i / lados))
        for i in range(lados):
            a, b = i / lados * 2, (i + 1) / lados * 2
            self.face(mat, [p(i, r, y0), p(i + 1, r, y0), p(i + 1, r1, y1), p(i, r1, y1)],
                      [(a, 0), (b, 0), (b, (y1 - y0) / 2), (a, (y1 - y0) / 2)], tinta)
            if tampa and r1 > 0:
                self.face(mat, [p(i, r1, y1), p(i + 1, r1, y1), (x, y1, z)], [(0, 0), (.3, 0), (.15, .3)], tinta)

    def fio(self, mat, a, b, flecha=0.35, esp=0.035, tinta=(.12, .12, .13), n=6):
        """Fio com barriga, feito de duas fitas em cruz. So as pontas seguem o entortamento."""
        if torto and not self.reta:
            a, b = torto.ponto(a), torto.ponto(b)
        self.pontas += [a, b]
        self.fios.update(range(len(self.faces), len(self.faces) + 4 * n))
        pts = [tuple(a[k] + (b[k] - a[k]) * i / n - (flecha * 4 * (i / n) * (1 - i / n) if k == 1 else 0) for k in range(3))
               for i in range(n + 1)]
        for p, q in zip(pts, pts[1:]):
            dx, dz = q[0] - p[0], q[2] - p[2]
            c = math.hypot(dx, dz) or 1
            for d in ((0, esp, 0), (-dz / c * esp, 0, dx / c * esp)):
                f = [p, q, tuple(q[k] + d[k] for k in range(3)), tuple(p[k] + d[k] for k in range(3))]
                self.faces.append((mat, f, [(0, 0), (1, 0), (1, .1), (0, .1)], tinta))
                self.faces.append((mat, f[::-1], [(0, 0), (1, 0), (1, .1), (0, .1)], tinta))

    def objeto(self, nome, pai=None, pos=(0, 0, 0)):
        verts, faces, mats, uvs, cores = [], [], [], [], []
        ordem = sorted({f[0] for f in self.faces})
        for mat, pts, uv, tinta in self.faces:
            faces.append(tuple(range(len(verts), len(verts) + len(pts))))
            verts += [bl(tuple(p[k] - pos[k] for k in range(3))) for p in pts]
            mats.append(ordem.index(mat)); uvs += uv; cores += [(*tinta, 1.0)] * len(pts)
        me = bpy.data.meshes.new(nome)
        me.from_pydata(verts, [], faces)
        for m in ordem:
            me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        me.polygons.foreach_set("material_index", mats)
        cam = me.uv_layers.new(name="UVMap")
        cam.data.foreach_set("uv", [c for p in uvs for c in p])
        cor = me.color_attributes.new("Cor", "FLOAT_COLOR", "CORNER")
        cor.data.foreach_set("color", [c for p in cores for c in p])
        me.color_attributes.active_color = cor
        me.color_attributes.render_color_index = 0
        me.update()
        return ligar(bpy.data.objects.new(nome, me), pai, pos)


def ligar(ob, pai, pos):
    bpy.context.scene.collection.objects.link(ob)
    ob.parent = pai
    ob.location = bl(pos)
    return ob


def ponto(nome, pos, giro=0.0, pai=None):
    """Marcador vazio. giro em graus em torno de y: 0 olha para o norte, -z."""
    if torto:  # giro 0 e 180 olham para paredes ao longo de x; 90 e -90, ao longo de z
        g = torto.giro(pos[0], pos[2], "z" if abs(giro) % 180 == 90 else "x")
        pos, giro = torto.ponto(pos), giro + math.degrees(g)
    ob = ligar(bpy.data.objects.new(nome, None), pai, pos)
    ob.rotation_euler = (0, 0, math.radians(giro))
    return ob


def exportar(caminho):
    destino = os.path.join(RAIZ, caminho)
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=destino, export_format="GLB", export_yup=True, export_normals=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True,
                              export_active_vertex_color_when_no_material=True, export_animations=False)
    print("EXPORTADO", caminho, os.path.getsize(destino))
