"""Mapa Beco. Rua de baixo em y=0, rua de cima em y=3, campinho em y=6 e mirante em y=9.

Convencao lida pelo mapa.gd:
  Pedaco_*            malha visivel, que recebe a luz dos postes nos vertices
  Fundo               casario distante, sem colisao
  <piso>_N-convcolonly  colisao; o piso escolhe o som do passo
  Lampada_<tipo>_<setor>_N   lampada quebravel (tipos: poste, tubo, bulbo), ligada a caixa do setor
  Nasce_<A|B|T>_N     nascimento da equipe A, da B ou do boneco de treino
  Bot_<zona>_N        nascimento de bot, usado quando a zona esta aberta
  Portao_<zona>_<preco>_<largura em dm>_N   portao que abre uma zona
  Caixa_<setor>_N     caixa de energia do setor, virada para o sul mais o giro
  Refem_<zona>_N      lugar onde um refem pode estar
  Ronda_<rota>_<N>    pontos de uma ronda, na ordem
  Extracao_N          para onde levar os refens
  Loja_N              lugar onde a loja funciona a qualquer hora
"""
import math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from malha import Malha, limpar, exportar, ponto

limpar()
random.seed(32)
M = Malha()
cont = {"col": 0, "lamp": 0}
ROSA, AZUL, VERDE, AMAR = (1, .66, .62), (.56, .76, .96), (.62, .88, .68), (1, .86, .52)
BRANCO, CREME, LILAS = (1, 1, 1), (1, .93, .8), (.82, .7, .95)
CX_AZUL = (.22, .46, .82)


def colisao(piso, x0, x1, y0, y1, z0, z1):
    m = Malha()
    m.caixa("liso", x0, x1, y0, y1, z0, z1, celula=99)
    cont["col"] += 1
    m.objeto(f"{piso}_{cont['col']}-convcolonly")


def rampa(piso, x0, x1, z_baixo, z_alto, y0, y1):
    """Colisao de escada: uma rampa lisa. Os degraus sao so visuais."""
    m = Malha()
    a, b, c, d = (x0, y0, z_baixo), (x1, y0, z_baixo), (x1, y1, z_alto), (x0, y1, z_alto)
    e, f = (x0, y0 - .5, z_alto), (x1, y0 - .5, z_alto)
    g, h = (x0, y0 - .5, z_baixo), (x1, y0 - .5, z_baixo)
    uv = [(0, 0)] * 4
    for p in ([a, b, c, d], [g, e, f, h], [d, c, f, e], [a, g, h, b], [a, d, e, g], [b, h, f, c]):
        m.face("liso", p, uv)
    cont["col"] += 1
    m.objeto(f"{piso}_{cont['col']}-convcolonly")


def bloco(mat, x0, x1, y0, y1, z0, z1, tinta=BRANCO, faces="NSLOC", piso="concreto", **k):
    M.caixa(mat, x0, x1, y0, y1, z0, z1, tinta, faces, **k)
    if piso:
        colisao(piso, x0, x1, y0, y1, z0, z1)


def escada(x0, x1, z0, z1, y0, y1, piso="concreto"):
    """Sobe indo para o norte, de z0 ate z1 (z1 < z0)."""
    n = round((y1 - y0) / .25)
    pz, py = (z0 - z1) / n, (y1 - y0) / n
    for i in range(n):
        z, y = z0 - i * pz, y0 + i * py
        M.quad("cimento", (x0, y, z), (x1 - x0, 0, 0), (0, py, 0), (.74, .74, .74))
        M.quad("cimento", (x0, y + py, z), (x1 - x0, 0, 0), (0, 0, -pz), (1.0, 1.0, .96))
    # A rampa comeca meio degrau antes, para o pe ficar perto do degrau desenhado
    rampa(piso, x0, x1, z0, z1, y0, y1)


def painel(mat, lado, x, y, z, larg, alt, tinta=BRANCO):
    """Imagem colada na parede. lado: direcao para onde ela olha. x,z: centro da base."""
    e, L = .03, larg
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


def poste(x, z, y, dx, dz):
    """Poste de concreto com braco na direcao (dx, dz)."""
    M.cilindro("concreto", x, z, y, y + 5.2, .13, (.85, .85, .82), 6, .1)
    colisao("concreto", x - .11, x + .11, y, y + 5.2, z - .11, z + .11)
    bx, bz = x + dx, z + dz
    M.caixa("metal", min(x, bx) - .03, max(x, bx) + .03, y + 4.1, y + 4.16, min(z, bz) - .03, max(z, bz) + .03, celula=9)
    M.cilindro("metal", bx, bz, y + 3.98, y + 4.14, .2, (.7, .7, .7), 6, .07)
    lampada("poste", bx, y + 3.9, bz)
    return (x, y + 5.05, z)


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
escada(5.9, 7, 11.6, 8, 0, 3)   # laje leste, para ninguem ficar la sem ser alcancado
M.caixa("concreto", 7, 7.02, 0, 3, 8, 11.6, faces="L"); M.caixa("concreto", 5.88, 5.9, 0, 3, 8, 11.6, faces="O")
bloco("cimento", -9.2, -8, 2.5, 3, 0, 2, faces="C")

# ---------------------------------------------------------------- casa 1, com interior: x -8..-1.25, z 0..8
E = .2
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
lampada("bulbo", -5.2, 2.35, 2.2)
lampada("bulbo", -5.2, 2.35, 6.2)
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
M.caixa("concreto", -2.1, -2.0, 3, 5.6, 4.9, 5.0, celula=1.5)
lampada("bulbo", -2.05, 5.3, 4.8)

# prancha entre as lajes
bloco("madeira", -5.1, -3.9, 2.92, 3.02, -1.2, .2, faces="NSLOCB", piso="madeira")

# ---------------------------------------------------------------- casa 2: laje na altura da rua de cima
bloco("tijolo", -8, -1.25, 0, 3, -9, -1, faces="NSL", topo="concreto")
M.quad("concreto", (-8, 3, -1), (6.75, 0, 0), (0, 0, -8))
bloco("tijolo", -1.45, -1.25, 3, 3.8, -7, -1)
bloco("tijolo", -8, -5.2, 3, 3.6, -1.2, -1)
bloco("tijolo", -3.8, -1.45, 3, 3.6, -1.2, -1)
bloco("tijolo", -6.6, -4.6, 3, 4.1, -5.4, -5.2)
M.cilindro("liso", -3.0, -4.2, 3, 4.25, .68, CX_AZUL, 8, .58)
colisao("metal", -3.55, -2.45, 3, 4.25, -4.75, -3.65)
painel("grafite", "L", -1.25, .4, -.2 - 3.2, 3.2, 1.6)

# ---------------------------------------------------------------- casa 3 e lado oeste de cima
bloco("reboco", -8, -1.25, 3, 6, -16, -9, AZUL, topo="concreto")
porta("L", -1.25, 3, -11, AZUL); janela("L", -1.25, 4, -13.5, True)
janela("N", -5, 4, -16, True); janela("S", -5, 4.2, -9, False); porta("N", -3, 3, -16)
M.cilindro("liso", -6, -12, 6, 7.2, .7, CX_AZUL, 8, .6)

# ---------------------------------------------------------------- casas do lado leste
bloco("reboco", 1.25, 7, 0, 3, 3, 8, AMAR, topo="concreto")
porta("O", 1.25, 0, 6.6); janela("O", 1.25, 1.1, 4.4, True); janela("S", 5.4, 1.1, 8, False); janela("N", 4, 1.1, 3, True)
bloco("tijolo", 1.25, 1.45, 3, 3.85, 3.0, 4.2)
bloco("tijolo", 1.25, 1.45, 3, 3.85, 5.6, 8)
bloco("tijolo", 1.45, 7, 3, 3.6, 3, 3.2)
bloco("tijolo", 6.8, 7, 3, 3.6, 3.2, 8)
bloco("reboco", 1.25, 7, 0, 6.2, -10, 1, VERDE, topo="telha")
for z in (-1.0, -4.2):
    janela("O", 1.25, 1.2 if z > -2 else 4.2, z)
porta("S", 4.5, 0, 1); janela("S", 2.6, 1.1, 1, False); janela("S", 5.6, 4.0, 1, True)
janela("L", 7, 4.3, -7, True); janela("L", 7, 1.2, -.3 + .3, False); porta("N", 3, 3, -10); janela("N", 5.4, 4, -10, True)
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
        bloco(mat, cx[0], cx[1], y0 - (1 if y0 else 0), y0 + alt, cx[2], cx[3], tinta, "NSLOC")
        meio = (a + b) / 2
        for h in range(int(alt // 2.9)):
            for d in (-.9, .9):
                px, pz = ((fixo, meio + d) if lado in "LO" else (meio + d, fixo))
                if h == 0 and d < 0: porta(lado, px, y0, pz, tons[(i + 1) % len(tons)])
                else: janela(lado, px, y0 + 1.1 + h * 2.9, pz)
        a, i = b, i + 1


fachada("L", 8, 20, -9.2, 0, (CREME, VERDE, LILAS))
bloco("tijolo", -12, -9.2, 0, 7.4, 0, 8, faces="L")
janela("L", -9.2, 5, 4, True)
bloco("reboco", -12, -8, 0, 7.8, -16, 0, CREME, "LS")
janela("L", -8, 4.6, -3); janela("L", -8, 4.6, -6.5, True)
fachada("L", -24, -16, -9.2, 3, (AMAR, ROSA))
fachada("O", 8, 20, 9, 0, (AZUL, CREME, ROSA))
fachada("O", 1, 8, 9, 0, (LILAS, AMAR))
bloco("reboco", 9, 12, 0, 9.4, -5, 1, CREME, "O")
janela("O", 9, 5.6, -2, True)
fachada("O", -24, -5, 9, 3, (VERDE, CREME, ROSA, AZUL))
fachada("N", -9.2, 9, 20, 0, (AZUL, AMAR, CREME))
fachada("S", -9.2, -1.5, -24, 3, (CREME, VERDE, LILAS))
fachada("S", 1.5, 7, -24, 3, (ROSA, AZUL))
# ---------------------------------------------------------------- escadarias para o campinho
bloco("tijolo", -9.2, -1.5, 3, 9.2, -30, -27, faces="LNOC")
bloco("tijolo", 1.5, 7, 3, 9.2, -30, -27, faces="LNOC")
M.quad("tijolo", (-1.5, 3, -24), (0, 0, -3), (0, 5.6, 0)); M.quad("tijolo", (1.5, 3, -27), (0, 0, 3), (0, 5.6, 0)); M.quad("tijolo", (7, 3, -24), (0, 0, -3), (0, 5.6, 0))
bloco("reboco", 9, 12, 2, 11, -30, -24, LILAS, "OSC")
escada(-1.5, 1.5, -24, -30, 3, 6)
escada(7, 9, -24, -30, 3, 6)
# ---------------------------------------------------------------- campinho: x -12..12, z -50..-30, y 6
bloco("terra", -12, 12, 5.5, 6, -50, -30, faces="C", piso="terra")
bloco("tijolo", -12, -9.2, 3, 12, -30, -27, faces="NC"); bloco("tijolo", 9, 12, 3, 12, -30, -27, faces="NC")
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
bloco("reboco", -11.4, -8.2, 6, 8.6, -49.6, -47.2, AZUL, topo="telha")   # vestiario
porta("S", -9.8, 6, -47.2, AZUL)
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
for x0, x1 in ((-5.15, -5), (5, 5.15)):
    bloco("tijolo", x0, x1, 9, 9.7, -55, -50)
fachada("L", -66, -56, -9, 9, (CREME, VERDE)); fachada("O", -66, -56, 9, 9, (AZUL, AMAR))
bloco("concreto", -9, 9, 9, 10.0, -66.3, -66)
colisao("concreto", -9, 9, 10, 16, -66.3, -66)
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
    bloco("madeira", x - s / 2, x + s / 2, y, y + s, z - s / 2, z + s / 2, faces="NSLOC", piso="madeira", uv=(0, 0, .5, .5))
caixote(3.1, 8.55, 0); caixote(4.15, 8.55, 0); caixote(4.15, 8.55, 1.0)
caixote(1.8, 14.0, 0, 1.1); caixote(-2.2, 17.0, 0); caixote(4.4, 14.2, 0, 1.1); caixote(4.4, 14.2, 1.1, .8)
caixote(-4.6, -19.2, 3, 1.1); caixote(4.8, -20.5, 3, 1.1); caixote(4.0, -21.3, 3)
bloco("tijolo", -1.6, 1.6, 3, 4.1, -19.1, -18.9)
# botijoes, tambor e pneus
for x, z, y, c in ((1.0, 7.5, 0, (.2, .4, .75)), (-.95, -9.3, 3, (.2, .4, .75)), (8.7, .8 + 1, 0, (.75, .3, .2))):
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
    M.cilindro("metal", x + dx, z, y - .1, y + .04, .17, (.7, .7, .7), 6, .06)
    lampada("poste", x + dx, y - .16, z)
braco(1.25, 2.75, 4.0, -.6)
braco(9, 3.3, 4.6, -.7)
lampada("tubo", 4.2, 2.7, 1.1, 0)
lampada("tubo", -9.8, 8.4, -47.1, 0)
lampada("tubo", 0, 11.9, -60.85, 0)
braco(9, 7.4, -27, -.7)
caixote(-6.5, -36.5, 6, 1.1); caixote(6.4, -44, 6, 1.1); caixote(7.4, -43.6, 6); caixote(-3, -57.5, 9, 1.1)
for a, b in ((p8, p4), (p8, p6), (p8, p7), (p6, (-5, 9.2, -50)), (p7, p9), (p2, p1), (p1, p3), (p3, p4), (p4, p5), (p1, (9, 6, 10)), (p2, (-9.2, 5.4, 17)), (p4, (-9.2, 8, -20)), (p3, (1.25, 6.1, -5)), (p1, (-1.35, 5.6, 7.9))):
    for k in range(2):
        M.fio("liso", (a[0], a[1] - k * .22, a[2]), (b[0], b[1] - k * .22, b[2]), .5 + k * .15)

# varais atravessando o beco
def varal(a, b, n):
    M.fio("liso", a, b, .18, .02, (.8, .8, .8))
    for i in range(n):
        t = (i + .8) / (n + .6)
        x, z = a[0] + (b[0] - a[0]) * t, a[2] + (b[2] - a[2]) * t
        y = a[1] + (b[1] - a[1]) * t - .18 * 4 * t * (1 - t)
        c = random.choice((ROSA, AZUL, AMAR, BRANCO, VERDE, (.9, .3, .3)))
        w, h = random.choice(((.5, .6), (.4, .75), (.7, .55)))
        k = math.hypot(b[0] - a[0], b[2] - a[2]); ux, uz = (b[0] - a[0]) / k * w, (b[2] - a[2]) / k * w
        M.quad("camisa", (x - ux / 2, y - h, z - uz / 2), (ux, 0, uz), (0, h, 0), c, uv=(0, 0, 1, 1))
        M.quad("camisa", (x + ux / 2, y - h, z + uz / 2), (-ux, 0, -uz), (0, h, 0), c, uv=(0, 0, 1, 1))
varal((-1.35, 5.0, 3.2), (1.35, 5.0, 4.9), 4)
varal((-7.4, 4.9, 1.0), (-2.0, 4.9, 1.0), 6)
varal((2.0, 4.8, 7.4), (6.7, 4.8, 3.6), 5)
varal((-1.25, 5.7, -12.4), (1.25, 5.6, -12.8), 3)
for x, z, y0 in ((2.0, 7.4, 3), (6.7, 3.6, 3), (-7.4, 1.0, 3), (-2.0, 1.0, 3)):
    M.caixa("metal", x - .03, x + .03, y0, y0 + 1.95, z - .03, z + .03, celula=9)

# antenas
def antena(x, y, z):
    M.caixa("metal", x - .02, x + .02, y, y + 2, z - .02, z + .02, celula=9)
    for i in range(4):
        M.caixa("metal", x - .5 + i * .07, x + .5 - i * .07, y + 1.4 + i * .17, y + 1.43 + i * .17, z - .015, z + .015, celula=9)
for a in ((5, 6.2, -3), (-3, 6, -14), (4, 5.8, -14), (6.3, 3, 4.0), (-7.6, 3, -8)):
    antena(*a)
painel("placa_beco", "S", 2.3, 2.3, 8, 1.2, .6)

# ---------------------------------------------------------------- pedacos visiveis
pedacos = {}
for f in M.faces:
    n = len(f[1])
    cx, cz = sum(p[0] for p in f[1]) / n, sum(p[2] for p in f[1]) / n
    pedacos.setdefault((math.floor((cx + 12) / 8), math.floor((cz + 67) / 10)), Malha()).faces.append(f)
for (i, j), m in sorted(pedacos.items()):
    m.objeto(f"Pedaco_{i}_{j}")

# casario do morro, ao longe
F = Malha()
def monte(x, z, h, w):
    c = random.choice(((1, .8, .7), (.8, .9, 1), (1, .95, .8), (.8, 1, .85)))
    F.caixa("fachada", x - w / 2, x + w / 2, h - 7, h, z - w / 2, z + w / 2, c, "NSLOC", celula=99, uv=(0, 0, w / 8, 7 / 8))
for i in range(110):
    ang = random.uniform(math.radians(200), math.radians(340))  # norte: o morro sobe atras do mapa
    d = random.uniform(36, 78)
    monte(math.cos(ang) * d, -42 + math.sin(ang) * d * .95, 10 + (d - 32) * .42 + random.uniform(-1, 2), random.uniform(4, 7))
for i in range(34):
    ang = random.uniform(math.radians(-10), math.radians(190))
    d = random.uniform(30, 48)
    monte(math.cos(ang) * d, 0 + math.sin(ang) * d, random.uniform(5, 9), random.uniform(5, 8))
F.objeto("Fundo")

# ---------------------------------------------------------------- nascimentos
for i, (x, z, g) in enumerate(((0, 18, 0), (5, 17, 20), (-1.5, 13.5, 0), (7, 10, 0))):
    ponto(f"Nasce_A_{i}", (x, .05, z), g)
for i, (x, z, g) in enumerate(((0, -22, 180), (-6, -21, 200), (6.5, -18, 180), (-3, -17.6, 180))):
    ponto(f"Nasce_B_{i}", (x, 3.05, z), g)
ponto("Nasce_T_0", (0, .05, 9.6), 180)
for zona, lista in enumerate((((8, 0, 19), (-8, 0, 19), (-6.5, 0, -.5), (8, 0, 2.5), (-6, 3, -7.5)),
                              ((-8, 3, -23), (8, 3, -23), (0, 3, -15), (4, 3, -11), (-8, 3, -17)),
                              ((-11, 6, -45.5), (11, 6, -49), (-11, 6, -31), (11, 6, -31), (0, 6, -49)),
                              ((-8, 9, -65), (8, 9, -65), (0, 9, -65)))):
    for i, p in enumerate(lista):
        ponto(f"Bot_{zona}_{i}", (p[0], p[1] + .05, p[2]))
ponto("Portao_1_750_25_0", (0, 3, -9.7)); ponto("Portao_1_750_20_1", (8, 3, -5.6))
ponto("Portao_2_1250_30_2", (0, 3, -23.7)); ponto("Portao_2_1250_20_3", (8, 3, -23.7))
ponto("Portao_3_2000_20_4", (-6, 6, -49.7)); ponto("Portao_3_2000_20_5", (6, 6, -49.7))
ponto("Loja_0", (-6.8, 0, 13.5))
# Capture. Giro 0 olha para o sul, 90 para o leste, -90 para o oeste
for i, (x, y, z, g) in enumerate(((8.98, 1.35, 12.2, -90), (-6.6, 1.35, 8.02, 0), (1.23, 1.35, .3, -90), (-1.23, 4.35, -14.9, 90),
                                  (-8.7, 7.35, -47.18, 0), (2.62, 10.35, -62.2, 90))):
    ponto(f"Caixa_{i}_0", (x, y, z), g)
for i, (zona, x, y, z) in enumerate(((2, 10.4, 6, -48.8), (2, -10.2, 6, -32.4), (3, 0, 9, -64.8), (1, -8.3, 3, -22.9), (3, 7.6, 9, -57.4))):
    ponto(f"Refem_{zona}_{i}", (x, y + .05, z), 0)
for r, pts in enumerate((((0, 0, 5), (0, 0, .5), (7.9, 0, 2), (7.9, 0, 5.5), (4, 0, 2)),
                         ((0, 3, -12), (7.9, 3, -11), (7.9, 3, -20), (-6, 3, -20.5), (0, 3, -17)),
                         ((-4.5, 3, 2.2), (-4.5, 3, -3), (-2.2, 3, -7.8), (-2.4, 3, 6)),
                         ((-8, 6, -38), (8, 6, -38), (8, 6, -46), (-6, 6, -46)),
                         ((0, 6, -32), (-10.4, 6, -36.5), (0, 6, -49), (10.4, 6, -41)),
                         ((-6.5, 9, -58), (6.5, 9, -58), (6.5, 9, -64.5), (-6.5, 9, -64.5)),
                         ((6, 6, -48.2), (6, 9, -57.2), (-6, 9, -57.2), (-6, 6, -48.2)),
                         ((8, 3, -22), (0, 3, -22), (0, 6, -31.5), (8, 6, -31.5)))):
    for i, (x, y, z) in enumerate(pts):
        ponto(f"Ronda_{r}_{i}", (x, y + .05, z), 0)
ponto("Extracao_0", (0, .02, 17.6))
print("FACES", len(M.faces), "PEDACOS", len(pedacos), "COLISOES", cont["col"], "LAMPADAS", cont["lamp"])
exportar("mapas/beco/beco.glb")
