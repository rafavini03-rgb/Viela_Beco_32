"""Construtor de malhas low poly em coordenadas do Godot: x leste, y cima, z sul, em metros."""
import math, os
import bpy

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "viela--beco-32")


def limpar():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def bl(p):
    return (p[0], -p[2], p[1])


class Malha:
    """Junta faces e vira um objeto do Blender. Cada face: material, 4 ou 3 pontos, UVs e tinta."""
    def __init__(self):
        self.faces = []

    def face(self, mat, pts, uvs, tinta=(1, 1, 1)):
        self.faces.append((mat, pts, uvs, tinta))

    def quad(self, mat, o, u, v, tinta=(1, 1, 1), celula=1.0, uv=None):
        """Retangulo a partir da origem o. A frente e o lado de u x v.
        uv=None repete a textura a cada 2 m; uv=(u0,v0,u1,v1) estica uma imagem inteira."""
        lu, lv = math.dist((0, 0, 0), u), math.dist((0, 0, 0), v)
        nu, nv = max(1, round(lu / celula)), max(1, round(lv / celula))
        if uv is None:
            eixo = max(range(3), key=lambda i: abs(u[i]))
            eixo_v = max(range(3), key=lambda i: abs(v[i]))
            u0, v0 = o[eixo] / 2, o[eixo_v] / 2
            su = math.copysign(1, u[eixo]); sv = math.copysign(1, v[eixo_v])
            uv = (u0, v0, u0 + su * lu / 2, v0 + sv * lv / 2)
        for i in range(nu):
            for j in range(nv):
                pts, uvs = [], []
                for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                    a, b = a / nu, b / nv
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
        """Fio com barriga, feito de duas fitas em cruz."""
        pts = [tuple(a[k] + (b[k] - a[k]) * i / n - (flecha * 4 * (i / n) * (1 - i / n) if k == 1 else 0) for k in range(3))
               for i in range(n + 1)]
        for p, q in zip(pts, pts[1:]):
            dx, dz = q[0] - p[0], q[2] - p[2]
            c = math.hypot(dx, dz) or 1
            for d in ((0, esp, 0), (-dz / c * esp, 0, dx / c * esp)):
                f = [p, q, tuple(q[k] + d[k] for k in range(3)), tuple(p[k] + d[k] for k in range(3))]
                self.face(mat, f, [(0, 0), (1, 0), (1, .1), (0, .1)], tinta)
                self.face(mat, f[::-1], [(0, 0), (1, 0), (1, .1), (0, .1)], tinta)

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
