"""Mapa Beco. Rua de baixo em y=0, rua de cima em y=3, campinho em y=6 e mirante em y=9.

Convencao lida pelo mapa.gd:
  Pedaco_*            malha visivel, que recebe a luz dos postes nos vertices
  Fundo_*             morro, mato e casario distante, sem colisao
  <piso>_N-convcolonly  colisao; o piso escolhe o som do passo. Escadas usam -colonly, uma malha so
  Lampada_<tipo>_<setor>_N   lampada quebravel (tipos: poste, tubo, bulbo), ligada a caixa do setor
  Nasce_<A|B|T>_N     nascimento da equipe A, da B ou do boneco de treino
  Bot_<zona>_N        nascimento de bot, usado quando a zona esta aberta
  Portao_<zona>_<preco>_<largura em dm>_N   portao que abre uma zona
  Porta_<largura em dm>_N   porta de casa, que abre quando alguem anda na direcao dela
  Caixa_<setor>_N     caixa de energia do setor, virada para o sul mais o giro
  Refem_<zona>_N      lugar onde um refem pode estar
  Ronda_<rota>_<N>    pontos de uma ronda, na ordem
  Extracao_N          para onde levar os refens

As medidas deste arquivo sao de uma planta reta. No fim, malha.Torto curva os becos e as ruas, e
leva junto paredes, colisoes e marcadores. testes/torto.gd guarda o mesmo desvio, para os roteiros.
  Loja_N              lugar onde a loja funciona a qualquer hora
"""
import math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import malha
from malha import Malha, Torto, inteiro, limpar, exportar, ponto, RAIZ

limpar()
random.seed(32)
rv = random.Random(7)  # sorteio das plantas, separado para nao mudar as casas


def entre(pts, v):
    """Curva suave por pontos (posicao, valor), em ordem."""
    if v <= pts[0][0]: return pts[0][1]
    for (a, x), (b, y) in zip(pts, pts[1:]):
        if v <= b:
            t = (v - a) / (b - a)
            return x + (y - x) * t * t * (3 - 2 * t)
    return pts[-1][1]


# O beco serpenteia de leste a oeste enquanto sobe; as ruas que cruzam ondulam. O campinho fica reto.
CURVA = [(-68, .3), (-61, -.9), (-50, 1.6), (-28, 1.6), (-11, -2.0), (1, 1.7), (10, 0)]
ONDA = [(-30, 0), (-24, 1.1), (-16, 1.2), (-2, .5), (8, .6), (22, .7)]
def desvio(x, z):
    return (entre(CURVA, z), entre(ONDA, z) * math.sin(math.pi * max(-9, min(9, x)) / 9))
malha.torto = Torto(desvio, -18, 18, -70, 26)
M = Malha()
cont = {"col": 0, "lamp": 0}
ROSA, AZUL, VERDE, AMAR = (1, .66, .62), (.56, .76, .96), (.62, .88, .68), (1, .86, .52)
BRANCO, CREME, LILAS = (1, 1, 1), (1, .93, .8), (.82, .7, .95)
CX_AZUL = (.22, .46, .82)


def prisma(piso, x0, x1, z0, z1, baixo, cima):
    """Colisao de um retangulo da planta, com altura baixo(z) e cima(z). Onde a planta curva, vira
    varios pedacos convexos, com no maximo 1,5 cm de diferenca para a parede desenhada."""
    T = malha.torto
    if not T.solto:
        for eixo, lados in ((0, [((x0, z), (x1, z)) for z in (z0, z1)]), (2, [((x, z0), (x, z1)) for x in (x0, x1)])):
            nos = T.cortes(lados[0][0][eixo // 2], lados[0][1][eixo // 2], eixo)
            pior = 0
            for a, b in lados:
                A, B = T.ponto((a[0], 0, a[1])), T.ponto((b[0], 0, b[1]))
                L = math.hypot(B[0] - A[0], B[2] - A[2])
                for t in nos:
                    P = T.ponto((a[0] + (b[0] - a[0]) * t, 0, a[1] + (b[1] - a[1]) * t))
                    pior = max(pior, abs((P[0] - A[0]) * (B[2] - A[2]) - (P[2] - A[2]) * (B[0] - A[0])) / L)
            if pior > .015:
                t = min(nos, key=lambda t: abs(t - .5))
                if eixo == 0:
                    m = x0 + (x1 - x0) * t
                    prisma(piso, x0, m, z0, z1, baixo, cima); prisma(piso, m, x1, z0, z1, baixo, cima)
                else:
                    m = z0 + (z1 - z0) * t
                    prisma(piso, x0, x1, z0, m, baixo, cima); prisma(piso, x0, x1, m, z1, baixo, cima)
                return
    m = Malha()
    c = [(x, z) for x, z in ((x0, z1), (x1, z1), (x1, z0), (x0, z0))]
    B, C = [(x, baixo(z), z) for x, z in c], [(x, cima(z), z) for x, z in c]
    for f in (C, B[::-1], *([B[i], B[(i + 1) % 4], C[(i + 1) % 4], C[i]] for i in range(4))):
        m.face("liso", f, [(0, 0)] * 4)
    cont["col"] += 1
    m.objeto(f"{piso}_{cont['col']}-convcolonly")


def colisao(piso, x0, x1, y0, y1, z0, z1):
    prisma(piso, x0, x1, z0, z1, lambda z: y0, lambda z: y1)


def rampa(piso, x0, x1, z_baixo, z_alto, y0, y1, cheia=False):
    """Colisao de escada: uma rampa lisa. Os degraus sao so visuais. cheia: macica ate o chao.

    E uma malha unica, e nao varios prismas: na emenda de dois corpos, quem subia correndo travava."""
    m = Malha(); L, A = z_baixo - z_alto, y1 - y0; e = .5
    m.quad("liso", (x0, y0, z_baixo), (x1 - x0, 0, 0), (0, A, -L), celula=99)
    b0, b1 = (y0 - e, y0 - e) if cheia else (y0 - e, y1 - e)
    m.quad("liso", (x0, b1, z_alto), (x1 - x0, 0, 0), (0, b0 - b1, L), celula=99)
    m.quad("liso", (x0, b0, z_baixo), (x1 - x0, 0, 0), (0, y0 - b0, 0), celula=99)
    m.quad("liso", (x1, b1, z_alto), (x0 - x1, 0, 0), (0, y1 - b1, 0), celula=99)
    ks = [0.0, *(malha.torto.cortes(z_baixo, z_alto, 2)), 1.0]
    for x, s in ((x0, 1), (x1, -1)):
        for a, b in zip(ks, ks[1:]):
            p = lambda t, u, v: (x, u + (v - u) * t, z_baixo - L * t)
            m.face("liso", [p(b, b0, b1), p(a, b0, b1), p(a, y0, y1), p(b, y0, y1)][::s], [(0, 0)] * 4)
    cont["col"] += 1
    m.objeto(f"{piso}_{cont['col']}-colonly")


def bloco(mat, x0, x1, y0, y1, z0, z1, tinta=BRANCO, faces="NSLOC", piso="concreto", **k):
    M.caixa(mat, x0, x1, y0, y1, z0, z1, tinta, faces, **k)
    if piso:
        colisao(piso, x0, x1, y0, y1, z0, z1)


def escada(x0, x1, z0, z1, y0, y1, piso="concreto", lados=""):
    """Sobe indo para o norte, de z0 ate z1 (z1 < z0). lados: L, O e N fecham os lados soltos ate o chao."""
    n = round((y1 - y0) / .25)
    pz, py = (z0 - z1) / n, (y1 - y0) / n
    for i in range(n):
        z, y = z0 - i * pz, y0 + i * py
        M.quad("cimento", (x0, y, z), (x1 - x0, 0, 0), (0, py, 0), (.74, .74, .74))
        M.quad("cimento", (x0, y + py, z), (x1 - x0, 0, 0), (0, 0, -pz), (1.0, 1.0, .96))
        if "L" in lados: M.quad("concreto", (x1, y0, z), (0, 0, -pz), (0, y + py - y0, 0))
        if "O" in lados: M.quad("concreto", (x0, y0, z - pz), (0, 0, pz), (0, y + py - y0, 0))
    if "N" in lados: M.quad("concreto", (x1, y0, z1), (x0 - x1, 0, 0), (0, y1 - y0 - .2, 0))
    # A rampa comeca meio degrau antes, para o pe ficar perto do degrau desenhado
    rampa(piso, x0, x1, z0, z1, y0, y1, bool(lados))


def painel(mat, lado, x, y, z, larg, alt, tinta=BRANCO, e=.03):
    """Imagem colada na parede. lado: direcao para onde ela olha. x,z: centro da base."""
    L = larg
    o, u = {"S": ((x - L / 2, y, z + e), (L, 0, 0)), "N": ((x + L / 2, y, z - e), (-L, 0, 0)),
            "L": ((x + e, y, z + L / 2), (0, 0, -L)), "O": ((x - e, y, z - L / 2), (0, 0, L))}[lado]
    M.quad(mat, o, u, (0, alt, 0), tinta, celula=1.0, uv=(0, 0, 1, 1))


def janela(lado, x, y, z, acesa=None):
    acesa = random.random() < .45 if acesa is None else acesa
    painel("janela_acesa" if acesa else "janela_apagada", lado, x, y, z, 1, 1)


def porta(lado, x, y, z, tinta=BRANCO):
    painel("porta", lado, x, y, z, 1, 2.05, tinta)


def setor(x, z):
    """Parte da rede eletrica: 0 Largo, 1 casa, 2 beco, 3 Rua de Cima, 4 Campinho, 5 Mirante."""
    if z > 8: return 0
    if z > -5: return 1 if x < -1.25 else 2
    return 3 if z > -24 else 4 if z > -50 else 5


def lampada(tipo, x, y, z, giro=0):
    cont["lamp"] += 1
    ponto(f"Lampada_{tipo}_{setor(x, z)}_{cont['lamp']}", (x, y, z), giro)


def bulbo(x, z, teto):
    """Lampada pendurada no teto por um fio."""
    M.caixa("liso", x - .012, x + .012, teto - .4, teto, z - .012, z + .012, (.15, .15, .16), "NSLO", celula=9)
    lampada("bulbo", x, teto - .45, z)


def cupula(x, z, y, raio):
    M.cilindro("metal", x, z, y, y + .15, raio, (.7, .7, .7), 6, .065)
    M.face("metal", [(x + raio * math.cos(-k * math.pi / 3), y, z - raio * math.sin(-k * math.pi / 3)) for k in range(6)], [(0, 0)] * 6, (.9, .85, .7))


def poste(x, z, y, dx, dz):
    """Poste de concreto com braco na direcao (dx, dz)."""
    with inteiro(x, z):
        return _poste(x, z, y, dx, dz)


def _poste(x, z, y, dx, dz):
    M.cilindro("concreto", x, z, y, y + 5.2, .13, (.85, .85, .82), 6, .1)
    colisao("concreto", x - .11, x + .11, y, y + 5.2, z - .11, z + .11)
    bx, bz = x + dx, z + dz
    M.caixa("metal", min(x, bx) - .03, max(x, bx) + .03, y + 4.1, y + 4.16, min(z, bz) - .03, max(z, bz) + .03, celula=9)
    cupula(bx, bz, y + 3.98, .2)
    lampada("poste", bx, y + 3.9, bz)
    return (x, y + 5.05, z)


# ---------------------------------------------------------------- plantas
def touceira(mat, x, z, y, t, tinta=BRANCO, onde=None, alt=None):
    """Duas folhas de papel em cruz. mat: mato, moita ou copa."""
    onde = onde or M
    a = rv.uniform(0, math.pi); alt = alt or t
    with inteiro(x, z):
        for k in (0, math.pi / 2):
            ux, uz = math.cos(a + k) * t, math.sin(a + k) * t
            onde.quad(mat, (x - ux / 2, y - .03, z - uz / 2), (ux, 0, uz), (0, alt, 0), tinta, 99, (0, 0, 1, 1))


def arvore(x, z, y, alt, onde=None, tinta=BRANCO):
    onde = onde or M
    with inteiro(x, z):
        onde.cilindro("madeira", x, z, y - .3, y + alt * .62, .17, tuple(.75 * c for c in tinta), 5, .1, tampa=False)
        for k in range(3):
            a = k * 2 * math.pi / 3 + x; ox, oz = math.cos(a) * alt * .13, math.sin(a) * alt * .13
            touceira("copa", x + ox, z + oz, y + alt * (.42 + .1 * k), alt * .55, tinta, onde)


def bananeira(x, z, y, alt, onde=None, tinta=BRANCO):
    onde = onde or M
    with inteiro(x, z):
        onde.cilindro("liso", x, z, y - .3, y + alt * .5, .11, tuple(c * k for c, k in zip(tinta, (.45, .6, .3))), 5, .08, tampa=False)
        for k in range(6):  # folhas que sobem e caem para fora
            a = k * math.pi / 3 + x * 2; dx, dz = math.cos(a), math.sin(a)
            lx, lz, w = -dz, dx, alt * .11
            P = [(0, .48), (.24, .86), (.52, .8)]
            for j, ((d0, h0), (d1, h1)) in enumerate(zip(P, P[1:])):
                pts = [(x + dx * d * alt + lx * w * e, y + h * alt, z + dz * d * alt + lz * w * e) for d, h, e in ((d0, h0, -1), (d0, h0, 1), (d1, h1, 1), (d1, h1, -1))]
                onde.face("bananeira", pts, [(0, j / 2), (1, j / 2), (1, j / 2 + .5), (0, j / 2 + .5)], tinta)


def matos(a, b, y, n, t=(.3, .55)):
    """Mato que nasce no pe da parede, de a ate b."""
    for i in range(n):
        k = (i + rv.uniform(.1, .9)) / n
        touceira("mato", a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, y, rv.uniform(*t))


def vaso(x, z, y, t=.55):
    with inteiro(x, z):
        M.cilindro("liso", x, z, y, y + .3, .13, (.72, .36, .24), 6, .19)
        colisao("concreto", x - .15, x + .15, y, y + .3, z - .15, z + .15)
        touceira("moita", x, z, y + .28, t)


# ---------------------------------------------------------------- casas por dentro
E = .2
def vao_porta(centro, y=0, larg=1.1): return (centro, larg, y, y + 2.1, True)
def vao_janela(centro, y=0, larg=1.1): return (centro, larg, y + 1, y + 2, False)


def parede(eixo, f0, f1, a0, a1, y0, y1, mat, tinta=BRANCO, vaos=(), pontas=False):
    """Parede ao longo de x ou z, entre f0 e f1 no outro eixo, com portas e janelas abertas."""
    def seg(a, b, ya, yb, faces):
        c = (a, b, ya, yb, f0, f1) if eixo == "x" else (f0, f1, ya, yb, a, b)
        bloco(mat, *c, tinta, faces)
    lados, ini, fim = ("NS", "O", "L") if eixo == "x" else ("LO", "N", "S")
    a = a0
    for centro, larg, base, topo, eh_porta in sorted(vaos):
        b0, b1 = centro - larg / 2, centro + larg / 2
        seg(a, b0, y0, y1, lados + fim + (ini if a > a0 or pontas else ""))
        if base > y0: seg(b0, b1, y0, base, lados + "C")
        if topo < y1: seg(b0, b1, topo, y1, lados + "B")
        if eh_porta:
            cont["porta"] = cont.get("porta", 0) + 1; m = (f0 + f1) / 2
            ponto(f"Porta_{round(larg * 10)}_{cont['porta']}", (centro, base, m) if eixo == "x" else (m, base, centro), 0 if eixo == "x" else 90)
        a = b1
    seg(a, a1, y0, y1, lados + (ini if a > a0 or pontas else "") + (fim if pontas else ""))


def laje(x0, x1, y0, y1, z0, z1, mat="concreto", topo=None, furo=None, faces="CB", tinta=BRANCO):
    """Piso ou teto, com um furo retangular (x0, x1, z0, z1) para a escada."""
    if furo is None:
        bloco(mat, x0, x1, y0, y1, z0, z1, tinta, faces, topo=topo); return
    a, b, c, d = furo
    for p0, p1, q0, q1, lado in ((x0, a, z0, z1, ""), (b, x1, z0, z1, ""), (a, b, z0, c, "S"), (a, b, d, z1, "N")):
        if p1 - p0 > .01 and q1 - q0 > .01: bloco(mat, p0, p1, y0, y1, q0, q1, tinta, faces + lado, topo=topo)
    for x, lado in ((a, 1), (b, -1)):  # beiradas do furo ao longo de z
        if x0 + .01 < x < x1 - .01:
            M.quad(mat, (x, y0, d if lado > 0 else c), (0, 0, (c - d) * lado), (0, y1 - y0, 0), tinta)


def casa(x0, x1, y0, y1, z0, z1, mat, tinta=BRANCO, norte=(), sul=(), leste=(), oeste=(), topo="concreto", furo=None, lados="NSL", forro=.2, chao=True):
    """Casa oca: quatro paredes com vaos, chao e teto. lados: faces de fora que aparecem na beirada do teto."""
    t = y1 - forro
    parede("z", x0, x0 + E, z0, z1, y0, t, mat, tinta, oeste, True); parede("z", x1 - E, x1, z0, z1, y0, t, mat, tinta, leste, True)
    parede("x", z0, z0 + E, x0 + E, x1 - E, y0, t, mat, tinta, norte); parede("x", z1 - E, z1, x0 + E, x1 - E, y0, t, mat, tinta, sul)
    laje(x0, x1, t, y1, z0, z1, mat, topo, furo, "C" + ("" if furo else lados), tinta)
    if furo:
        if "S" in lados: M.quad(mat, (x0, t, z1), (x1 - x0, 0, 0), (0, forro, 0), tinta)
        if "L" in lados: M.quad(mat, (x1, t, z1), (0, 0, z0 - z1), (0, forro, 0), tinta)
        if "N" in lados: M.quad(mat, (x1, t, z0), (x0 - x1, 0, 0), (0, forro, 0), tinta)
    a, b, c, d = furo or (x1 - E, x1 - E, z0 + E, z0 + E)
    for p0, p1, q0, q1 in ((x0 + E, a, z0 + E, z1 - E), (b, x1 - E, z0 + E, z1 - E), (a, b, z0 + E, c), (a, b, d, z1 - E)):
        if p1 - p0 > .01 and q1 - q0 > .01: M.quad("concreto", (p0, t, q0), (p1 - p0, 0, 0), (0, 0, q1 - q0), (.9, .88, .84))
    if not chao: return
    bloco("cimento", x0 + E, x1 - E, y0 - .5, y0, z0 + E, z1 - E, (.9, .8, .72), "C")
    for lista, ao_longo, m in ((norte, "x", z0 + E / 2), (sul, "x", z1 - E / 2), (oeste, "z", x0 + E / 2), (leste, "z", x1 - E / 2)):
        for centro, larg, base, topo_, eh_porta in lista:   # soleira
            if eh_porta and base == y0:
                q = (centro - larg / 2, centro + larg / 2, m - E / 2, m + E / 2)
                bloco("cimento", *(q[:2] if ao_longo == "x" else q[2:]), y0 - .5, y0, *(q[2:] if ao_longo == "x" else q[:2]), (.8, .72, .66), "C")


def encosta(x, z, w, p):
    """O lado comprido do movel acompanha a parede. Avisa se uma ponta dele atravessa a parede."""
    T = malha.torto; eixo = "z" if p > w else "x"
    for a, b in ((x + i * w / 2, z + k * p / 2) for i in (-1, 1) for k in (-1, 1)):
        curvo = T.ponto((x, 0, b) if eixo == "z" else (a, 0, z))
        with inteiro(x, z, eixo): d = math.dist(curvo, T.ponto((x, 0, b) if eixo == "z" else (a, 0, z)))
        if d > .1: print("MOVEL TORTO em (%.1f, %.1f): %.2f m fora da linha da parede" % (x, z, d))
    return inteiro(x, z, eixo)


def cama(x, z, y, cor):
    with encosta(x, z, 1, 1.9):
        bloco("madeira", x - .5, x + .5, y, y + .32, z - .95, z + .95, piso="madeira", celula=1)
        bloco("liso", x - .47, x + .47, y + .32, y + .5, z - .92, z + .92, cor, piso="madeira", celula=1)
        M.caixa("liso", x - .35, x + .35, y + .5, y + .6, z - .85, z - .5, (.95, .95, .92), celula=1)


def movel(x, z, y, w, h, p, mat="madeira", cor=BRANCO, piso="madeira"):
    with encosta(x, z, w, p): bloco(mat, x - w / 2, x + w / 2, y, y + h, z - p / 2, z + p / 2, cor, piso=piso, celula=.8)


def sofa(x, z, y, cor, lado=1):
    """Encosto para o norte com lado 1, para o sul com -1."""
    with encosta(x, z, 1.8, .8):
        bloco("liso", x - .9, x + .9, y, y + .42, z - .4, z + .4, cor, piso="madeira", celula=1)
        a, b = (z - .4, z - .2) if lado > 0 else (z + .2, z + .4)
        bloco("liso", x - .9, x + .9, y + .42, y + .85, a, b, cor, piso="madeira", celula=1)


# ---------------------------------------------------------------- chao
bloco("terra", -9.2, 9, -.5, 0, 8, 20, faces="C", piso="terra")
bloco("cimento", -1.25, 1.25, -.5, 0, -2, 8, faces="C")
bloco("cimento", 1.25, 7, -.5, 0, 1, 3, faces="C")
bloco("cimento", 7, 9, -.5, 0, 1, 8, faces="C")
bloco("cimento", -8, -1.25, -.5, 0, -1, 0, faces="C")
bloco("cimento", -1.25, 1.25, 2.5, 3, -16, -8, faces="C")
bloco("cimento", 1.25, 7, 2.5, 3, -12, -10, faces="C")
bloco("cimento", 7, 9, 2.5, 3, -16, -5, faces="C")
bloco("cimento", -9.2, 9, 2.5, 3, -24, -16, faces="C")
escada(-1.25, 1.25, -2, -8, 0, 3)
escada(7, 9, 1, -5, 0, 3)
escada(-9.2, -8, 8, 2, 0, 3)
escada(5.7, 6.8, 11.6, 8, 0, 3, lados="LO")   # laje leste, para ninguem ficar la sem ser alcancado
bloco("cimento", -9.2, -8, 2.5, 3, 0, 2, faces="C")

# ---------------------------------------------------------------- casa 1, com interior: x -8..-1.25, z 0..8
R1 = ROSA
def parede_casa(x0, x1, y0, y1, z0, z1, faces="NSLO"):
    bloco("reboco", x0, x1, y0, y1, z0, z1, R1, faces)
# leste, com porta em z 2..3.1 e janela aberta em z 5.2..6.4
for z0, z1, y0, y1 in ((0, 2, 0, 2.8), (3.1, 5.2, 0, 2.8), (6.4, 8, 0, 2.8), (2, 3.1, 2.1, 2.8), (5.2, 6.4, 0, 1.0), (5.2, 6.4, 2, 2.8)):
    parede_casa(-1.25 - E, -1.25, y0, y1, z0, z1, "LONSCB")
# sul, com porta em x -4.6..-3.5
for x0, x1, y0 in ((-8, -4.6, 0), (-3.5, -1.45, 0), (-4.6, -3.5, 2.1)):
    parede_casa(x0, x1, y0, 2.8, 8 - E, 8, "NSLOB")
parede_casa(-8, -1.45, 0, 2.8, 0, E, "NS")
parede_casa(-8, -8 + E, 0, 2.8, E, 8 - E, "LO")
# divisoria interna com passagem
parede_casa(-8 + E, -4.4, 0, 2.8, 4.2, 4.35, "NSL")
bloco("cimento", -8, -1.25, -.5, 0, 0, 8, (.9, .8, .72), "C")
bloco("concreto", -8.0, -1.25, 2.8, 3, 0, 8, faces="NSLOCB")
# moveis
bloco("madeira", -7.6, -6.2, 0, .75, 5.6, 6.4, piso="madeira", celula=.7)
bloco("madeira", -3.2, -2.2, 0, 1.0, .25, .75, (.8, .7, .6), piso="madeira", celula=.7)
bloco("liso", -7.7, -6.9, 0, 1.6, .3, 1.0, (.85, .9, .92), piso="metal", celula=.8)
painel("grafite", "N", -6.2, 1.0, 4.2, 1.2, .8)
bulbo(-5.2, 2.2, 2.8); bulbo(-5.2, 6.2, 2.8)
ponto("Porta_11_101", (-1.25 - E / 2, 0, 2.55), 90); ponto("Porta_11_102", (-4.05, 0, 8 - E / 2), 0)
# laje da casa 1: muretas com vao no varal, na prancha e na escada
for z0, z1 in ((.0, 2.6), (3.8, 8)):
    bloco("tijolo", -1.45, -1.25, 3, 3.85, z0, z1)
bloco("tijolo", -8, -1.45, 3, 3.85, 7.8, 8)
bloco("tijolo", -8, -7.8, 3, 3.85, 2, 7.8)
bloco("tijolo", -8, -5.2, 3, 3.6, 0, .2)
bloco("tijolo", -3.8, -1.45, 3, 3.6, 0, .2)
# caixa d'agua sobre pilares, que da cobertura na laje
bloco("tijolo", -7.4, -6.0, 3, 4.0, 5.9, 7.2)
M.cilindro("liso", -6.7, 6.55, 4.0, 5.1, .72, CX_AZUL, 8, .62)
colisao("metal", -7.3, -6.1, 4.0, 5.1, 5.95, 7.15)
bloco("concreto", -2.1, -2.0, 3, 5.6, 4.9, 5.0, celula=1.5)
lampada("bulbo", -2.05, 5.3, 4.8)

# prancha entre as lajes
bloco("madeira", -5.1, -3.9, 2.92, 3.02, -1.2, .2, faces="NSLOCB", piso="madeira")

# ---------------------------------------------------------------- casa 2: laje na altura da rua de cima
casa(-8, -1.25, 0, 3, -9, -1, "tijolo", sul=[vao_porta(-4.5)], furo=(-7.8, -6.45, -6.7, -3.3), lados="SL")
escada(-7.8, -6.45, -2.2, -6.7, 0, 3, lados="LN")
bloco("tijolo", -6.45, -6.35, 0, 2.8, -6.7, -2.2, faces="LONS")
bloco("tijolo", -6.45, -6.35, 3, 3.6, -6.3, -3.2); bloco("tijolo", -8, -6.45, 3, 3.6, -3.3, -3.2)
movel(-2.0, -5.0, 0, .8, .75, 1.8); movel(-1.75, -7.9, 0, .5, 1.7, 1.2, cor=(.7, .6, .5)); movel(-4.2, -8.4, 0, 1.6, .9, .6, "liso", (.85, .88, .9), "metal")
movel(-6.0, -7.9, 0, .9, .9, .9, cor=(.8, .7, .6)); painel("prateleira", "S", -2.9, .9, -8.8, 1.0, 1.4)
parede("x", -6.05, -5.9, -5.0, -3.2, 0, 2.8, "reboco", CREME, pontas=True)
bulbo(-3.6, -3.4, 2.8); bulbo(-4.6, -7.4, 2.8)
bloco("tijolo", -1.45, -1.25, 3, 3.8, -7, -1)
bloco("tijolo", -8, -5.2, 3, 3.6, -1.2, -1)
bloco("tijolo", -3.8, -1.45, 3, 3.6, -1.2, -1)
bloco("tijolo", -6.35, -4.6, 3, 4.1, -5.4, -5.2)
M.cilindro("liso", -3.0, -4.2, 3, 4.25, .68, CX_AZUL, 8, .58)
colisao("metal", -3.55, -2.45, 3, 4.25, -4.75, -3.65)
painel("grafite", "L", -1.25, .4, -.2 - 3.2, 3.2, 1.6)

# ---------------------------------------------------------------- casa 3 e lado oeste de cima
casa(-8, -1.25, 3, 6, -16, -9, "reboco", AZUL, norte=[vao_porta(-3, 3)], leste=[vao_porta(-11, 3), vao_janela(-13.5, 3)])
janela("N", -5.6, 4, -16, True); janela("S", -5, 4.2, -9, False)
parede("x", -12.75, -12.6, -7.8, -4.4, 3, 5.8, "reboco", CREME, pontas=True)
cama(-7.2, -14.7, 3, (.75, .3, .3)); movel(-5.0, -15.5, 3, 1.2, 1.8, .55, cor=(.75, .65, .55)); movel(-4.8, -13.05, 3, .6, .55, .5)
sofa(-5.6, -12.1, 3, (.3, .45, .4)); movel(-5.6, -9.5, 3, 1.4, .5, .5); movel(-5.6, -9.45, 3.5, .8, .55, .35, "liso", (.12, .12, .14))
movel(-2.2, -9.6, 3, 1.0, .9, .6, "liso", (.9, .9, .88), "metal")
bulbo(-4.6, -11.0, 5.8); bulbo(-5.6, -14.3, 5.8)
M.cilindro("liso", -6, -12, 6, 7.2, .7, CX_AZUL, 8, .6)

# ---------------------------------------------------------------- casas do lado leste
casa(1.25, 7, 0, 3, 3, 8, "reboco", AMAR, norte=[vao_porta(3)], oeste=[vao_porta(6.6), vao_janela(4.4)], lados="NSLO")
janela("S", 5.4, 1.1, 8, False); janela("N", 5.3, 1.1, 3, True)
sofa(5.5, 7.25, 0, (.55, .3, .25), -1); movel(5.3, 3.5, 0, 1.5, .5, .5); movel(5.3, 3.45, .5, .9, .6, .35, "liso", (.12, .12, .14))
movel(4.0, 5.3, 0, 1.1, .75, .8); movel(6.5, 5.2, 0, .5, 1.8, 1.2, cor=(.8, .7, .6))
bulbo(4.0, 5.6, 2.8)
bloco("tijolo", 1.25, 1.45, 3, 3.85, 3.0, 4.2)
bloco("tijolo", 1.25, 1.45, 3, 3.85, 5.6, 8)
bloco("tijolo", 1.45, 7, 3, 3.6, 3, 3.2)
bloco("tijolo", 6.8, 7, 3, 3.6, 3.2, 8)
casa(1.25, 7, 0, 6.2, -10, 1, "reboco", VERDE, norte=[vao_porta(3, 3)], sul=[vao_porta(4.5)], oeste=[vao_janela(-4.2, 3)], topo="telha", lados="NSLO", forro=.4)
random.random(); janela("O", 1.25, 1.2, -1.0)   # o sorteio a mais mantem as outras casas como eram
FURO = (5.45, 6.8, -7.0, -3.3)
laje(1.45, 6.8, 2.8, 3, -9.8, .8, "concreto", "cimento", FURO)
escada(5.45, 6.8, -2, -7, 0, 3, lados="ON")
bloco("reboco", 5.35, 5.45, 0, 2.8, -7.0, -2.0, VERDE, "LONS")   # sem ela, a cabeca bate na beirada do teto
bloco("tijolo", 5.35, 5.45, 3, 3.9, -6.6, -3.2); bloco("tijolo", 5.45, 6.8, 3, 3.9, -3.3, -3.2)
sofa(2.7, -2.6, 0, (.35, .3, .5)); movel(2.7, .45, 0, 1.4, .5, .5); movel(2.7, .5, .5, .9, .6, .35, "liso", (.12, .12, .14))
parede("x", -5.15, -5.0, 1.45, 3.6, 0, 2.8, "reboco", CREME, pontas=True)
movel(1.8, -8.0, 0, .6, .9, 2.0, "liso", (.88, .9, .9), "metal"); movel(3.6, -7.6, 0, .9, .75, 1.3); movel(5.0, -9.4, 0, .8, 1.7, .7, "liso", (.9, .92, .95), "metal")
cama(2.1, -1.0, 3, (.3, .4, .7)); cama(4.2, -1.0, 3, (.7, .6, .3)); movel(3.15, .4, 3, .6, .55, .5); movel(6.4, -9.2, 3, .7, 1.8, 1.0, cor=(.75, .65, .55))
movel(2.15, -8.6, 3, .6, .9, 1.4)
bulbo(3.6, -.9, 2.8); bulbo(3.8, -7.4, 2.8); bulbo(4.0, -2.6, 5.8); bulbo(3.6, -7.6, 5.8)
janela("S", 2.6, 1.1, 1, False); janela("S", 5.6, 4.0, 1, True)
janela("L", 7, 4.3, -7, True); janela("L", 7, 1.2, -.3 + .3, False); janela("N", 5.4, 4, -10, True)
bloco("tijolo", 1.25, 7, 3, 5.8, -16, -12, topo="telha")
porta("O", 1.25, 3, -14); janela("S", 4, 4, -12, False); janela("N", 5, 4, -16, True); janela("L", 7, 4, -14, True)

# ---------------------------------------------------------------- limite do mapa: casas altas e fechadas
def fachada(lado, a0, a1, fixo, y0, tons):
    """Fileira de casas de alturas e cores diferentes, viradas para dentro."""
    a, i = a0, 0
    while a < a1 - .1:
        b = min(a1, a + random.choice((3.5, 4.5, 5.0)))
        if a1 - b < 2: b = a1
        alt = random.choice((5.6, 6.6, 8.2, 8.8))
        mat, tinta = ("tijolo", BRANCO) if i % 3 == 1 else ("reboco", tons[i % len(tons)])
        cx = {"L": (fixo - 3, fixo, a, b), "O": (fixo, fixo + 3, a, b), "S": (a, b, fixo - 3, fixo), "N": (a, b, fixo, fixo + 3)}[lado]
        bloco(mat, cx[0], cx[1], y0 - (1 if y0 else 0), y0 + alt, cx[2], cx[3], tinta, "NSLOC", topo="concreto")
        meio = (a + b) / 2
        for h in range(int(alt // 2.9)):
            for d in (-.9, .9):
                px, pz = ((fixo, meio + d) if lado in "LO" else (meio + d, fixo))
                if h == 0 and d < 0: porta(lado, px, y0, pz, tons[(i + 1) % len(tons)])
                else: janela(lado, px, y0 + 1.1 + h * 2.9, pz)
        if rv.random() < .45:  # trepadeira que desce do telhado, entre as janelas
            h = rv.uniform(1.6, 3.0)
            px, pz = (fixo, meio) if lado in "LO" else (meio, fixo)
            painel("trepadeira", lado, px, y0 + alt - h, pz, .8, h, e=.07)
        cxm, czm = (cx[0] + cx[1]) / 2, (cx[2] + cx[3]) / 2
        if rv.random() < .4:
            with inteiro(cxm, czm): M.cilindro("liso", cxm, czm, y0 + alt, y0 + alt + 1.1, .62, CX_AZUL, 8, .54)
        elif rv.random() < .6:
            for _ in range(2): touceira("moita", cxm + rv.uniform(-.8, .8), czm + rv.uniform(-.8, .8), y0 + alt, rv.uniform(.8, 1.4))
        a, i = b, i + 1


fachada("L", 8, 20, -9.2, 0, (CREME, VERDE, LILAS))
bloco("tijolo", -12, -9.2, 0, 7.4, 0, 8, faces="LNSC", topo="concreto")
janela("L", -9.2, 5, 4, True)
bloco("reboco", -12, -8, 0, 7.8, -16, 0, CREME, "LSNC", topo="concreto")
janela("L", -8, 4.6, -3); janela("L", -8, 4.6, -6.5, True)
fachada("L", -24, -16, -9.2, 3, (AMAR, ROSA))
fachada("O", 8, 20, 9, 0, (AZUL, CREME, ROSA))
fachada("O", 1, 8, 9, 0, (LILAS, AMAR))
bloco("reboco", 9, 12, 0, 9.4, -5, 1, CREME, "ONSC", topo="concreto")
janela("O", 9, 5.6, -2, True)
fachada("O", -24, -5, 9, 3, (VERDE, CREME, ROSA, AZUL))
fachada("N", -9.2, 9, 20, 0, (AZUL, AMAR, CREME))
fachada("S", -9.2, -1.5, -24, 3, (CREME, VERDE, LILAS))
fachada("S", 1.5, 7, -24, 3, (ROSA, AZUL))
# ---------------------------------------------------------------- escadarias para o campinho
bloco("tijolo", -9.2, -1.5, 3, 9.2, -30, -27, faces="LNOC")
bloco("tijolo", 1.5, 7, 3, 9.2, -30, -27, faces="LNOC")
bloco("reboco", 9, 12, 2, 11, -27, -24, LILAS, "OSNC", topo="concreto")
escada(-1.5, 1.5, -24, -30, 3, 6)
escada(7, 9, -24, -30, 3, 6)
# ---------------------------------------------------------------- campinho: x -12..12, z -50..-30, y 6
bloco("terra", -12, 12, 5.5, 6, -50, -30, faces="C", piso="terra")
bloco("tijolo", -12, -9.2, 3, 12, -30, -27, faces="NSLC", topo="concreto"); bloco("tijolo", 9, 12, 3, 12, -30, -27, faces="NSOC", topo="concreto")
janela("N", -10.6, 8, -30, True); janela("N", -5, 7.2, -30, True); janela("N", 4, 7.2, -30, False)
fachada("L", -50, -30, -12, 6, (AMAR, LILAS, AZUL))
fachada("O", -50, -30, 12, 6, (ROSA, CREME, VERDE))
for s in (-1, 1):  # traves viradas para o meio
    x = s * 10
    for z in (-41.8, -38.2):
        bloco("liso", x - .06, x + .06, 6, 8.1, z - .06, z + .06, (.95, .95, .95), piso="metal", celula=3)
    M.caixa("liso", x - .06, x + .06, 8.0, 8.12, -41.8, -38.2, (.95, .95, .95), celula=2)
M.caixa("liso", -.05, .05, 6.0, 6.012, -49, -31, (.8, .76, .7), "C"); 
for a in range(12):  # circulo central
    t0, t1 = a / 12 * 2 * math.pi, (a + 1) / 12 * 2 * math.pi
    p = lambda t, r: (r * math.cos(t), 6.012, -40 - r * math.sin(t))
    M.face("liso", [p(t0, 2.4), p(t0, 2.52), p(t1, 2.52), p(t1, 2.4)], [(0, 0), (.1, 0), (.1, .1), (0, .1)], (.8, .76, .7))
for z in (-46.5, -33.5):  # arquibancadas, que servem de cobertura
    for k in range(3):
        bloco("concreto", -4 - k * .0, 4, 6 + k * .4, 6.4 + k * .4, z - .9 + k * .3 if z > -40 else z - .9, z + .9 if z > -40 else z + .9 - k * .3)
casa(-11.4, -8.2, 6, 8.6, -49.6, -47.2, "reboco", AZUL, sul=[vao_porta(-9.8, 6)], topo="telha", lados="NSLO", chao=False)   # vestiario
movel(-9.8, -49.15, 6, 2.2, .45, .4); bulbo(-9.8, -48.4, 8.4)
bloco("tijolo", 8.4, 11.4, 6, 7.1, -47.4, -47.2); bloco("tijolo", -11.4, -8.6, 6, 7.1, -34.2, -34)
# ---------------------------------------------------------------- mirante: x -9..9, z -66..-56, y 9
escada(-7, -5, -50, -56, 6, 9)
escada(5, 7, -50, -56, 6, 9)
bloco("tijolo", -5, 5, 6, 9, -56, -50, faces="SLO")
M.quad("cimento", (-5, 9, -50), (10, 0, 0), (0, 0, -6))
bloco("tijolo", -12, -7, 6, 13, -56, -50, faces="SLNC"); bloco("tijolo", 7, 12, 6, 13, -56, -50, faces="SONC")
painel("grafite", "S", 0, 6.4, -50, 4.4, 2.2)
bloco("cimento", -9, 9, 8.5, 9, -66, -56, faces="C")
bloco("tijolo", -5, -1.2, 9, 9.9, -50.2, -50); bloco("tijolo", 1.2, 5, 9, 9.9, -50.2, -50)
for x0, x1 in ((-5, -4.85), (4.85, 5)):  # para dentro: por cima da escada, bateria na cabeca de quem sobe
    bloco("tijolo", x0, x1, 9, 9.7, -55, -50.2, faces="NLOC")
fachada("L", -66, -56, -9, 9, (CREME, VERDE)); fachada("O", -66, -56, 9, 9, (AZUL, AMAR))
bloco("concreto", -9, 9, 9, 10.0, -66.3, -66)
colisao("concreto", -9, 9, 10, 16, -66.3, -66)
M.quad("alambrado", (-9, 10, -66.1), (18, 0, 0), (0, 2.4, 0), celula=2)
for x in (-8.9, -4.5, 0, 4.5, 8.9): M.caixa("metal", x - .04, x + .04, 10, 12.45, -66.16, -66.08, celula=3)
bloco("madeira", -2.6, 2.6, 9, 12, -63.4, -61, AMAR, topo="telha"); painel("placa_beco", "S", 0, 11.1, -61, 1.6, .8)  # quiosque
painel("prateleira", "S", -1.2, 9.4, -61, 1.6, 1.6); painel("prateleira", "S", 1.2, 9.4, -61, 1.6, 1.6)
bloco("madeira", -5.8, -4, 9, 9.5, -59.3, -58.8, piso="madeira"); bloco("madeira", 4, 5.8, 9, 9.5, -59.3, -58.8, piso="madeira")

# ---------------------------------------------------------------- vendinha da Neide
bloco("madeira", -8.2, -7.9, 0, 1.05, 11.4, 15.6, (.9, .75, .6), piso="madeira")
bloco("madeira", -8.3, -7.7, 1.05, 1.12, 11.3, 15.7, faces="NSLOCB", piso="madeira")
painel("prateleira", "L", -9.14, .5, 12.6, 2, 2); painel("prateleira", "L", -9.14, .5, 14.5, 1.8, 2)
painel("placa_vendinha", "L", -7.38, 2.62, 13.5, 3.6, .9)
M.caixa("madeira", -7.44, -7.38, 2.6, 3.54, 11.65, 15.35, celula=2)
for z in (11.4, 15.6):
    bloco("madeira", -7.6, -7.48, 0, 2.6, z - .06, z + .06, celula=2)
M.quad("telha", (-7.2, 2.5, 15.9), (0, 0, -4.8), (-2, .5, 0), (.9, .5, .42))
M.quad("telha", (-7.2, 2.5, 11.1), (0, 0, 4.8), (-2, .5, 0), (.5, .3, .28))
colisao("metal", -9.2, -7.2, 2.6, 2.75, 11.1, 15.9)
lampada("tubo", -8.2, 2.4, 13.5, 90)
# mesa e cadeiras de plastico, engradados
def mesa(x, z):
    with inteiro(x, z): _mesa(x, z)
def _mesa(x, z):
    bloco("liso", x - .45, x + .45, .7, .76, z - .45, z + .45, (.95, .8, .3), "NSLOCB", "madeira")
    M.caixa("liso", x - .05, x + .05, 0, .7, z - .05, z + .05, (.9, .75, .28), "NSLO")
    for dx, dz in ((-.8, 0), (.8, .1)):
        M.caixa("liso", x + dx - .2, x + dx + .2, .4, .46, z + dz - .2, z + dz + .2, (.92, .92, .9))
        s = math.copysign(.2, dx)
        M.caixa("liso", x + dx + s - .03, x + dx + s + .03, 0, .9, z + dz - .2, z + dz + .2, (.92, .92, .9))
mesa(-5.4, 12.2); mesa(-5.2, 15.2)
for x, y, z, c in ((-8.6, 0, 10.6, (.85, .25, .2)), (-8.1, 0, 10.6, (.85, .25, .2)), (-8.4, .35, 10.6, (.25, .4, .8))):
    M.caixa("liso", x - .22, x + .22, y, y + .34, z - .2, z + .2, c)
colisao("madeira", -8.82, -7.88, 0, .69, 10.4, 10.8)

# caixotes: cobertura e subida para a laje leste
def caixote(x, z, y, s=1.0):
    with inteiro(x, z): bloco("madeira", x - s / 2, x + s / 2, y, y + s, z - s / 2, z + s / 2, faces="NSLOC", piso="madeira", uv=(0, 0, .5, .5))
caixote(3.1, 8.55, 0); caixote(4.15, 8.55, 0); caixote(4.15, 8.55, 1.0)
caixote(1.8, 14.0, 0, 1.1); caixote(-2.2, 17.0, 0); caixote(4.4, 14.2, 0, 1.1); caixote(4.4, 14.2, 1.1, .8)
caixote(-4.6, -19.2, 3, 1.1); caixote(4.8, -20.5, 3, 1.1); caixote(4.0, -21.3, 3)
bloco("tijolo", -1.6, 1.6, 3, 4.1, -19.1, -18.9)
# botijoes, tambor e pneus
for x, z, y, c in ((1.0, 7.5, 0, (.2, .4, .75)), (-.95, -9.3, 3, (.2, .4, .75)), (8.7, 7.3, 0, (.75, .3, .2))):
    with inteiro(x, z):
        M.cilindro("metal", x, z, y, y + .55, .19, c, 8, .16)
        colisao("metal", x - .16, x + .16, y, y + .55, z - .16, z + .16)
for i in range(3):
    M.cilindro("liso", 7.6, 17.6, i * .22, i * .22 + .21, .36, (.14, .14, .15), 8, .33)
colisao("madeira", 7.3, 7.9, 0, .65, 17.3, 17.9)

# ---------------------------------------------------------------- postes, fios e lampadas de parede
p1 = poste(2.6, 10.6, 0, -.9, .6)
p2 = poste(-3.2, 18.6, 0, .4, -.9)
p3 = poste(-1.05, -8.6, 3, .8, 0)
p4 = poste(2.4, -18.4, 3, -.8, -.7)
p5 = poste(8.75, -10.5, 3, -.8, 0)
p6 = poste(-11.6, -44, 6, .9, 0)
p7 = poste(11.6, -36, 6, -.9, 0)
p8 = poste(-3.6, -30.6, 6, 0, -.9)
p9 = poste(3.8, -58, 9, -.9, 0)
def braco(x, y, z, dx):
    M.caixa("metal", min(x, x + dx), max(x, x + dx), y, y + .05, z - .025, z + .025, celula=9)
    cupula(x + dx, z, y - .1, .17)
    lampada("poste", x + dx, y - .16, z)
braco(1.25, 2.75, 4.0, -.6)
braco(9, 3.3, 4.6, -.7)
lampada("tubo", 4.2, 2.7, 1.1, 0)
lampada("tubo", -9.8, 8.4, -47.1, 0)
lampada("tubo", 0, 11.9, -60.85, 0)
braco(9, 7.4, -27, -.7)
caixote(-6.5, -36.5, 6, 1.1); caixote(6.4, -44, 6, 1.1); caixote(7.4, -43.6, 6); caixote(-3, -57.5, 9, 1.1)
for a, b in ((p8, p4), (p8, p6), (p8, p7), (p6, (-5, 9.2, -50)), (p7, p9), (p2, p1), (p1, p3), (p3, p4), (p4, p5), (p1, (9, 6, 10)), (p2, (-9.2, 5.4, 17)), (p4, (-9.2, 8, -20)), (p3, (1.25, 6.1, -5)), (p1, (-2.05, 5.7, 4.95))):
    for k in range(2):
        M.fio("liso", (a[0], a[1] - k * .22, a[2]), (b[0], b[1] - k * .22, b[2]), .5 + k * .15)

# varais atravessando o beco
def varal(a, b, n):
    M.fio("liso", a, b, .18, .02, (.8, .8, .8))
    a, b = malha.torto.ponto(a), malha.torto.ponto(b)
    R = Malha(reta=True)
    for i in range(n):
        t = (i + .8) / (n + .6)
        x, z = a[0] + (b[0] - a[0]) * t, a[2] + (b[2] - a[2]) * t
        y = a[1] + (b[1] - a[1]) * t - .18 * 4 * t * (1 - t)
        c = random.choice((ROSA, AZUL, AMAR, BRANCO, VERDE, (.9, .3, .3)))
        w, h = random.choice(((.5, .6), (.4, .75), (.7, .55)))
        k = math.hypot(b[0] - a[0], b[2] - a[2]); ux, uz = (b[0] - a[0]) / k * w, (b[2] - a[2]) / k * w
        R.quad("camisa", (x - ux / 2, y - h, z - uz / 2), (ux, 0, uz), (0, h, 0), c, uv=(0, 0, 1, 1))
        R.quad("camisa", (x + ux / 2, y - h, z + uz / 2), (-ux, 0, -uz), (0, h, 0), c, uv=(0, 0, 1, 1))
    M.faces += R.faces
varal((-1.35, 5.0, 2.3), (1.35, 5.0, 6.0), 4)
varal((-7.4, 4.9, 1.0), (-2.0, 4.9, 1.0), 6)
varal((2.0, 4.8, 7.4), (6.7, 4.8, 3.6), 5)
varal((-1.25, 5.7, -12.4), (1.25, 5.6, -12.8), 3)
for x, z, y0 in ((2.0, 7.4, 3), (6.7, 3.6, 3), (-7.4, 1.0, 3), (-2.0, 1.0, 3), (-1.35, 2.3, 3.1), (1.35, 6.0, 3.1)):
    M.caixa("metal", x - .03, x + .03, y0, y0 + 1.95, z - .03, z + .03, celula=9)

# antenas
def antena(x, y, z):
    with inteiro(x, z): _antena(x, y, z)
def _antena(x, y, z):
    M.caixa("metal", x - .02, x + .02, y, y + 2, z - .02, z + .02, celula=9)
    for i in range(4):
        M.caixa("metal", x - .5 + i * .07, x + .5 - i * .07, y + 1.4 + i * .17, y + 1.43 + i * .17, z - .015, z + .015, celula=9)
for a in ((5, 6.2, -3), (-3, 6, -14), (4, 5.8, -14), (6.3, 3, 4.0), (-7.6, 3, -8)):
    antena(*a)
painel("placa_beco", "S", 2.3, 2.3, 8, 1.2, .6)

# ---------------------------------------------------------------- mato, vasos e arvores
for a, b, y, n in (((-9.0, 16.2), (-9.0, 19.8), 0, 5), ((-8.6, 19.8), (8.6, 19.8), 0, 20), ((8.8, 13.4), (8.8, 19.6), 0, 9), ((8.8, 8.4), (8.8, 11.4), 0, 4),
                   ((-7.8, 8.2), (-5.0, 8.2), 0, 5), ((-3.2, 8.2), (-1.6, 8.2), 0, 3), ((1.5, 8.15), (2.4, 8.15), 0, 2), ((4.8, 8.2), (5.8, 8.2), 0, 2),
                   ((-1.1, 3.3), (-1.1, 7.6), 0, 4), ((1.1, 3.4), (1.1, 5.8), 0, 3), ((-7.8, -.85), (-5.2, -.85), 0, 4), ((-3.8, -.85), (-1.6, -.85), 0, 3), ((-7.8, -.12), (-5.4, -.12), 0, 3),
                   ((3.7, 2.85), (6.8, 2.85), 0, 4), ((8.85, 3.2), (8.85, 7.8), 0, 5), ((7.2, 7.85), (8.8, 7.85), 0, 3),
                   ((-9.0, -16.3), (-9.0, -23.8), 3, 7), ((-8.8, -23.85), (-1.8, -23.85), 3, 8), ((1.8, -23.85), (6.8, -23.85), 3, 6), ((8.85, -8), (8.85, -23.5), 3, 12),
                   ((-7.6, -16.15), (-3.8, -16.15), 3, 4), ((1.6, -16.15), (6.6, -16.15), 3, 5),
                   ((-11.85, -34.6), (-11.85, -46.8), 6, 18), ((11.85, -30.4), (11.85, -46.8), 6, 22), ((-11.6, -30.2), (-1.8, -30.2), 6, 12), ((1.8, -30.2), (6.8, -30.2), 6, 7),
                   ((-4.8, -49.85), (-2.6, -49.85), 6, 4), ((2.6, -49.85), (4.8, -49.85), 6, 4), ((7.4, -49.85), (11.6, -49.85), 6, 6),
                   ((-8.8, -65.85), (8.8, -65.85), 9, 24), ((-8.85, -56.4), (-8.85, -65.6), 9, 11), ((8.85, -56.4), (8.85, -65.6), 9, 11), ((-2.4, -63.55), (2.4, -63.55), 9, 5)):
    matos(a, b, y, n)
for x, z, y in ((-3.0, 1.2, 3), (-7.5, 4.4, 3), (-1.75, 7.5, 3), (4.6, 7.6, 3), (1.75, 3.5, 3), (-1.8, -6.6, 3), (-7.5, -1.6, 3), (-1.9, -8.6, 3), (-5.2, 8.35, 0), (1.55, -11.75, 3), (-8.7, -57.0, 9), (-2.9, -61.6, 9), (2.9, -61.6, 9)):
    vaso(x, z, y, rv.uniform(.45, .7))
for x, z, y, h in ((-6.4, 18.3, 0, 6.0), (11.1, -45.2, 6, 5.4), (-11.0, -36.0, 6, 5.0), (8.0, -61.8, 9, 5.2), (-8.0, -62.2, 9, 4.8)):
    arvore(x, z, y, h)
    with inteiro(x, z): colisao("madeira", x - .15, x + .15, y, y + h * .6, z - .15, z + .15)
for x, z, y, h in ((-11.3, -39.4, 6, 3.4), (11.3, -31.6, 6, 3.2), (-8.4, -58.6, 9, 3.0)):
    bananeira(x, z, y, h)
    with inteiro(x, z): colisao("madeira", x - .1, x + .1, y, y + h * .5, z - .1, z + .1)
for lado, x, y, z, w, h in (("O", 1.25, 1.2, 7.55, .8, 1.8), ("L", -1.25, 1.5, -6.2, 1.6, 1.5), ("O", 1.25, 4.0, -8.8, 1.4, 2.2), ("L", -1.25, 4.3, -15.3, 1.0, 1.7), ("S", -4.2, 6.3, -50, 1.4, 2.6), ("S", 4.2, 6.6, -50, 1.4, 2.4), ("S", 9.6, 9.4, -50, 2, 3.5), ("S", -10.8, 9.6, -50, 1.6, 3.3)):
    painel("trepadeira", lado, x, y, z, w, h, e=.06)

# ---------------------------------------------------------------- pedacos visiveis
pedacos = {}
for f in M.faces:
    n = len(f[1])
    cx, cz = sum(p[0] for p in f[1]) / n, sum(p[2] for p in f[1]) / n
    # O que tem poucas faces vai em pedacos maiores: menos chamadas de desenho
    g = 1 if f[0] in ("reboco", "tijolo", "concreto", "cimento", "terra") else 3
    pedacos.setdefault((g, math.floor((cx + 12) / (8 * g)), math.floor((cz + 67) / (10 * (g + 1) / 2))), Malha()).faces.append(f)
for (g, i, j), m in sorted(pedacos.items()):
    m.objeto(f"Pedaco_{g}_{i}_{j}")

# ---------------------------------------------------------------- morro em volta: chao, casario e mato, sem colisao
F = Malha(reta=True)
AREAS = ((-12.2, 12.2, -30, 23), (-15, 15, -50, -27), (-12.2, 12.2, -66.3, -50))
NIVEL = [(-62, 9), (-52, 6), (-36, 6), (-26, 3), (-14, 3), (-8, 0)]
def distancia(x, z):
    """Quanto falta para chegar na area do jogo. Negativo: dentro dela."""
    x -= entre(CURVA, z)
    r = []
    for x0, x1, z0, z1 in AREAS:
        dx, dz = max(x0 - x, x - x1), max(z0 - z, z - z1)
        r.append(math.hypot(max(dx, 0), max(dz, 0)) if max(dx, dz) > 0 else max(dx, dz))
    return min(r)
def morro(x, z):
    """Altura do terreno: acompanha a ladeira, sobe dos lados e fecha o horizonte com serras."""
    d = max(0, distancia(x, z))
    n = max(0, min(1, (-50 - z) / 25)); s_ = max(0, min(1, (z - 5) / 25))
    sobe = .22 + .16 * n - .27 * s_
    onda = (math.sin(x * .17 + 1) * math.cos(z * .13) + .6 * math.sin(x * .31 + z * .23)) * min(1, d / 14)
    return entre(NIVEL, z) - 1.1 + .8 * min(1, d / 3) + sobe * max(0, d - 2) + max(0, d - 45) * .5 + onda


GX, GZ, G = (-92, 93), (-144, 101), 5
NOITE = (.3, .36, .42)
for x in range(*GX, G):
    for z in range(*GZ, G):
        c = [(x, z + G), (x + G, z + G), (x + G, z), (x, z)]
        if max(distancia(*p) for p in c) < -1: continue
        k = rv.uniform(.8, 1.1)
        F.face("grama", [(a, morro(a, b), b) for a, b in c], [(a / 4, -b / 4) for a, b in c], tuple(k * t for t in NOITE))


def casa_longe(x, z, w, p, andares):
    """Casa apoiada no morro. As janelas da textura tem 2 m, e a parede sempre mostra janelas inteiras."""
    cantos = [morro(a, b) for a in (x - w / 2, x + w / 2) for b in (z - p / 2, z + p / 2)]
    topo, base = max(cantos) + .5 + 2 * andares, min(cantos) - 1
    c = random.choice(((1, .8, .7), (.8, .9, 1), (1, .95, .8), (.8, 1, .85)))
    x0, x1, z0, z1, H = x - w / 2, x + w / 2, z - p / 2, z + p / 2, topo - base
    for o, u in (((x0, base, z1), (w, 0, 0)), ((x1, base, z0), (-w, 0, 0)), ((x1, base, z1), (0, 0, -p)), ((x0, base, z0), (0, 0, p))):
        k = random.randrange(4) / 4; L = abs(u[0] + u[2])
        F.quad("fachada", o, u, (0, H, 0), c, 99, (k, 1 - H / 8, k + L / 8, 1))
    F.quad(random.choice(("telha", "concreto")), (x0, topo, z1), (w, 0, 0), (0, 0, -p), (.42, .4, .46), 99)
    if random.random() < .3:
        F.cilindro("liso", x - w * .2, z + p * .15, topo, topo + 1.1, .6, tuple(.4 * k for k in CX_AZUL), 6, .52)


def verde(x, z, perto):
    y = morro(x, z); t = tuple(k * rv.uniform(.8, 1.15) for k in (.34, .4, .42)); q = rv.random()
    if q < (.4 if perto else .6): arvore(x, z, y, rv.uniform(5, 8.5), F, t)
    elif q < .55: bananeira(x, z, y, rv.uniform(3, 4.5), F, t)
    else: touceira("moita", x, z, y - .1, rv.uniform(1.6, 3.0), t, F, rv.uniform(1.2, 2.0))


# Um quarteirao a cada 7,6 m: a casa nunca passa do seu quadrado, entao nenhuma entra na outra
P = 7.6; casas = 0
for i in range(-12, 13):
    for k in range(-19, 14):
        x, z = i * P + random.uniform(-.7, .7), k * P + random.uniform(-.7, .7)
        w, p, andares = random.choice((4, 6)), random.choice((4, 6)), random.choice((1, 1, 2, 2, 3))
        d = distancia(x, z)
        if d < 2 or d > 68: continue
        chance = .3 if z > 24 else .8 if z < -66 else .62
        if d > (11 if z < -66 else 7) and random.random() < chance:
            casa_longe(x, z, w, p, andares); casas += 1
        else:
            for _ in range(3 if d < 16 else 1 + (d < 40)):
                a, b = x + rv.uniform(-2.6, 2.6), z + rv.uniform(-2.6, 2.6)
                if distancia(a, b) > 2.4: verde(a, b, d < 16)
for _ in range(150):  # mato baixo logo atras do mirante, onde da para olhar de perto
    x, z = rv.uniform(-20, 20), rv.uniform(-79, -67)
    if distancia(x, z) > .5:
        touceira(rv.choice(("mato", "mato", "moita")), x, z, morro(x, z) - .1, rv.uniform(.7, 1.5), (.34, .4, .42), F)
quadros = {}
for f in F.faces:
    cx, cz = (sum(p[e] for p in f[1]) / len(f[1]) for e in (0, 2))
    quadros.setdefault((int(cx > 0), int(cz > -40)), Malha(reta=True)).faces.append(f)
for (i, j), m in sorted(quadros.items()): m.objeto(f"Fundo_{i}_{j}")
print("CASAS AO LONGE", casas, "FACES DO FUNDO", len(F.faces))

# ---------------------------------------------------------------- nascimentos
for i, (x, z, g) in enumerate(((0, 18, 0), (5, 17, 20), (-1.5, 13.5, 0), (7, 10, 0))):
    ponto(f"Nasce_A_{i}", (x, .05, z), g)
for i, (x, z, g) in enumerate(((0, -22, 180), (-6, -21, 200), (6.5, -18, 180), (-3, -17.6, 180))):
    ponto(f"Nasce_B_{i}", (x, 3.05, z), g)
ponto("Nasce_T_0", (0, .05, 9.6), 180)
for zona, lista in enumerate((((8, 0, 19), (-8, 0, 19), (-6.5, 0, -.5), (8, 0, 2.5), (-6, 3, -7.5), (-3, 0, -7.4), (4.4, 3, -8.8)),
                              ((-8, 3, -23), (8, 3, -23), (0, 3, -15), (4, 3, -11), (-8, 3, -17), (-3.2, 3, -14.8)),
                              ((-11, 6, -45.5), (11, 6, -49), (-11, 6, -31), (11, 6, -31), (0, 6, -49)),
                              ((-8, 9, -65), (8, 9, -65), (0, 9, -65)))):
    for i, p in enumerate(lista):
        ponto(f"Bot_{zona}_{i}", (p[0], p[1] + .05, p[2]))
ponto("Portao_1_750_25_0", (0, 3, -9.7)); ponto("Portao_1_750_20_1", (8, 3, -5.6))
ponto("Portao_1_750_11_6", (3, 3, -9.88))
ponto("Portao_2_1250_30_2", (0, 3, -23.7)); ponto("Portao_2_1250_20_3", (8, 3, -23.7))
ponto("Portao_3_2000_20_4", (-6, 6, -49.7)); ponto("Portao_3_2000_20_5", (6, 6, -49.7))
ponto("Loja_0", (-6.8, 0, 13.5))
# Capture. Giro 0 olha para o sul, 90 para o leste, -90 para o oeste
for i, (x, y, z, g) in enumerate(((8.98, 1.35, 12.2, -90), (-6.6, 1.35, 8.02, 0), (1.23, 1.35, .3, -90), (-1.23, 4.35, -14.9, 90),
                                  (-8.7, 7.35, -47.18, 0), (2.62, 10.35, -62.2, 90))):
    ponto(f"Caixa_{i}_0", (x, y, z), g)
for i, (zona, x, y, z) in enumerate(((2, 10.4, 6, -48.8), (2, -10.2, 6, -32.4), (3, 0, 9, -64.8), (1, -8.3, 3, -22.9), (3, 7.6, 9, -57.4),
                                       (1, -6.2, 3, -14.4), (1, 4.6, 3, -8.6), (2, -9.0, 6, -48.3))):
    ponto(f"Refem_{zona}_{i}", (x, y + .05, z), 0)
for r, pts in enumerate((((0, 0, 5), (3.2, 0, 6.4), (3, 0, 2), (4.5, 0, -1.6), (7.9, 0, 2), (7.9, 0, 5.5), (0, 0, .5)),
                         ((0, 3, -12), (7.9, 3, -11), (7.9, 3, -20), (-6, 3, -20.5), (-3, 3, -14.6), (-3, 3, -10.6)),
                         ((-4.5, 3, 2.2), (-4.5, 3, -3), (-2.2, 3, -7.8), (-4.6, 0, -4), (-2.4, 3, 6)),
                         ((-8, 6, -38), (8, 6, -38), (8, 6, -46), (-6, 6, -46)),
                         ((0, 6, -32), (-10.4, 6, -36.5), (0, 6, -49), (10.4, 6, -41)),
                         ((-6.5, 9, -58), (6.5, 9, -58), (6.5, 9, -64.5), (-6.5, 9, -64.5)),
                         ((6, 6, -48.2), (6, 9, -57.2), (-6, 9, -57.2), (-6, 6, -48.2)),
                         ((8, 3, -22), (0, 3, -22), (0, 6, -31.5), (8, 6, -31.5)))):
    for i, (x, y, z) in enumerate(pts):
        ponto(f"Ronda_{r}_{i}", (x, y + .05, z), 0)
ponto("Extracao_0", (0, .02, 17.6))
# cada ponta de fio tem que encostar em alguma coisa que nao seja fio
from mathutils.bvhtree import BVHTree
firmes = [f[1] for i, f in enumerate(M.faces) if i not in M.fios and f[0] != "camisa"]
arv = BVHTree.FromPolygons([p for f in firmes for p in f], [tuple(range(k, k + len(f))) for f, k in zip(firmes, __import__("itertools").accumulate([0] + [len(f) for f in firmes]))])
for p in M.pontas:
    perto = arv.find_nearest(p)[3]
    if perto > .16: print("FIO SOLTO em (%.2f, %.2f, %.2f), a %.2f m de tudo" % (*p, perto))
print("FACES", len(M.faces), "PEDACOS", len(pedacos), "COLISOES", cont["col"], "LAMPADAS", cont["lamp"])
exportar("mapas/beco/beco.glb")
T = malha.torto
with open(os.path.join(RAIZ, "testes/torto.gd"), "w", encoding="utf-8", newline="\n") as f:
    f.write("""extends RefCounted
## Feito por ferramentas/gerar_mapa.py. Leva um ponto da planta reta para o mapa curvo, para os
## roteiros usarem as mesmas medidas do gerador.

const X0 := %.1f
const Z0 := %.1f
const PASSO := %.1f
const NX := %d
const NZ := %d
const NOS: Array[Vector2] = [%s]


static func em(p: Vector3) -> Vector3:
	var a := clampf((p.x - X0) / PASSO, 0, NX - 1)
	var b := clampf((p.z - Z0) / PASSO, 0, NZ - 1)
	var i := mini(int(a), NX - 2)
	var k := mini(int(b), NZ - 2)
	var d := NOS[k * NX + i].lerp(NOS[k * NX + i + 1], a - i).lerp(NOS[(k + 1) * NX + i].lerp(NOS[(k + 1) * NX + i + 1], a - i), b - k)
	return p + Vector3(d.x, 0, d.y)
""" % (T.x0, T.z0, T.PASSO, T.nx, T.nz, ", ".join("Vector2(%.4f, %.4f)" % n for fila in T.nos for n in fila)))
