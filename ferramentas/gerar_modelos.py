"""Pistola em primeira pessoa e boneco dos jogadores."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from malha import Malha, limpar, exportar, ponto

ESCURO, CINZA, PELE = (.24, .24, .28), (.46, .47, .52), (.55, .38, .29)


def pistola():
    """Frente para -z. Origem no punho. Pecas moveis ficam em nos proprios."""
    limpar()
    m = Malha()
    c = lambda mat, *a, **k: m.caixa(mat, *a, celula=.5, uv=(0, 0, .5, .5), **k)
    c("metal", -.014, .014, .028, .05, -.17, .03, tinta=ESCURO)          # armacao
    c("madeira", -.016, .016, -.075, .03, -.012, .034, tinta=(.75, .6, .5))  # cabo
    c("metal", -.004, .004, -.008, .0, -.07, -.012, tinta=ESCURO)        # guarda-mato
    c("metal", -.004, .004, -.008, .03, -.074, -.066, tinta=ESCURO)
    c("metal", -.003, .003, .002, .028, -.04, -.033, tinta=CINZA)        # gatilho
    m.objeto("Corpo")
    m = Malha()
    c("metal", -.016, .016, .05, .084, -.18, .036, tinta=CINZA)
    c("metal", -.003, .003, .084, .092, -.174, -.166, tinta=(1, .55, .2))   # massa de mira
    c("metal", -.011, -.004, .084, .092, .022, .03, tinta=ESCURO)
    c("metal", .004, .011, .084, .092, .022, .03, tinta=ESCURO)
    c("metal", -.007, .007, .058, .073, -.186, -.18, tinta=(.05, .05, .05))
    m.objeto("Ferrolho")
    m = Malha()
    c("metal", -.011, .011, -.085, .02, -.008, .026, tinta=ESCURO)
    m.objeto("Carregador")
    m = Malha()
    c("liso", -.026, .026, -.07, .012, -.02, .05, tinta=PELE)
    c("liso", -.03, .03, -.1, -.045, .035, .075, tinta=PELE)
    c("camisa", -.04, .04, -.145, -.05, .075, .4, tinta=(.32, .42, .72))
    m.objeto("MaoDireita")
    m = Malha()
    c("liso", -.034, .012, -.085, -.02, -.035, .02, tinta=PELE)
    c("liso", -.075, -.02, -.12, -.06, .0, .06, tinta=PELE)
    c("camisa", -.12, -.04, -.17, -.08, .06, .4, tinta=(.32, .42, .72))
    m.objeto("MaoEsquerda")
    ponto("Cano", (0, .066, -.2))
    exportar("modelos/pistola.glb")


def boneco():
    """1,75 m, frente para -z. Cada membro gira na propria articulacao."""
    limpar()
    BR = (1, 1, 1)
    def peca(nome, pos, itens):
        m = Malha()
        for mat, cx, tinta, faces in itens:
            m.caixa(mat, *cx, tinta=tinta, faces=faces, celula=.4, uv=(0, 0, 1, 1))
        m.objeto(nome, pos=pos)
    peca("Tronco", (0, .82, 0), [("camisa", (-.21, .21, .82, 1.42, -.12, .12), BR, "NSLOCB")])
    peca("Cabeca", (0, 1.44, 0), [
        ("liso", (-.12, .12, 1.44, 1.72, -.125, .125), PELE, "SLOB"), ("rosto", (-.12, .12, 1.44, 1.72, -.125, .125), PELE, "N"),
        ("liso", (-.13, .13, 1.66, 1.75, -.13, .135), (.16, .16, .2), "NSLOCB"), ("liso", (-.11, .11, 1.66, 1.68, -.23, -.13), (.16, .16, .2), "NSLOCB")])
    for s, n in ((-1, "E"), (1, "D")):
        x = lambda a, b: (min(s * a, s * b), max(s * a, s * b))
        peca("Braco" + n, (s * .265, 1.36, 0), [("camisa", (*x(.21, .32), 1.1, 1.41, -.06, .06), BR, "NSLOCB"),
                                               ("liso", (*x(.22, .31), .8, 1.1, -.05, .05), PELE, "NSLOB")])
        peca("Perna" + n, (s * .105, .84, 0), [("liso", (*x(.015, .195), .1, .84, -.09, .09), (.22, .26, .38), "NSLOB"),
                                              ("liso", (*x(.01, .2), 0, .1, -.17, .1), (.8, .8, .78), "NSLOCB")])
    exportar("modelos/boneco.glb")



def maos(esq, dirz=0.0):
    """Mao direita no punho e esquerda no ponto dado (x, y, z)."""
    m = Malha()
    c = lambda mat, *a, **k: m.caixa(mat, *a, celula=.5, uv=(0, 0, .5, .5), **k)
    c("liso", -.026, .026, -.07, .012, -.02 + dirz, .05 + dirz, tinta=PELE)
    c("liso", -.03, .03, -.1, -.045, .035 + dirz, .075 + dirz, tinta=PELE)
    c("camisa", -.04, .04, -.145, -.05, .075 + dirz, .4 + dirz, tinta=(.32, .42, .72))
    m.objeto("MaoDireita")
    m = Malha()
    c = lambda mat, *a, **k: m.caixa(mat, *a, celula=.5, uv=(0, 0, .5, .5), **k)
    x, y, z = esq
    c("liso", x - .035, x + .03, y - .05, y, z - .045, z + .04, tinta=PELE)
    c("camisa", x - .1, x - .015, y - .13, y - .035, z + .03, z + .4, tinta=(.32, .42, .72))
    m.objeto("MaoEsquerda")


def longa(nome, corpo, ferrolho, carregador, esq, cano, arma_y=0):
    limpar()
    for peca, itens in (("Corpo", corpo), ("Ferrolho", ferrolho), ("Carregador", carregador)):
        m = Malha()
        for mat, tinta, cx in itens:
            m.caixa(mat, *cx, tinta=tinta, celula=.5, uv=(0, 0, .5, .5))
        m.objeto(peca)
    maos(esq)
    ponto("Cano", cano)
    exportar(f"modelos/{nome}.glb")


MAD, CLARO, MIRA = (.8, .62, .5), (.62, .63, .68), (1, .55, .2)
CABO = ("madeira", (.6, .5, .45), (-.016, .016, -.08, .03, -.012, .034))


def submetralhadora():
    longa("submetralhadora", [CABO, ("metal", ESCURO, (-.022, .022, .025, .085, -.2, .06)), ("metal", CINZA, (-.01, .01, .045, .065, -.3, -.2)),
        ("metal", ESCURO, (-.006, .006, .05, .062, .06, .24)), ("metal", ESCURO, (-.012, .012, -.03, .07, .23, .25)),
        ("metal", MIRA, (-.003, .003, .085, .1, -.19, -.182)), ("metal", ESCURO, (-.012, -.005, .085, .1, .03, .038)), ("metal", ESCURO, (.005, .012, .085, .1, .03, .038))],
        [("metal", CLARO, (.022, .034, .06, .072, -.09, -.06))],
        [("metal", CINZA, (-.012, .012, -.12, .03, -.115, -.08))], (0, .025, -.16), (0, .055, -.32))


def escopeta():
    longa("escopeta", [CABO, ("metal", ESCURO, (-.022, .022, .02, .085, -.12, .06)), ("metal", CINZA, (-.013, .013, .055, .08, -.52, -.12)),
        ("metal", ESCURO, (-.011, .011, .03, .052, -.46, -.12)), ("madeira", MAD, (-.02, .02, -.03, .07, .06, .3)), ("metal", MIRA, (-.004, .004, .08, .092, -.51, -.5))],
        [("madeira", MAD, (-.024, .024, .02, .058, -.36, -.22))],
        [("liso", (.8, .2, .16), (-.01, .01, .012, .03, -.07, -.02))], (0, .02, -.29), (0, .067, -.54))


def fuzil():
    longa("fuzil", [CABO, ("metal", ESCURO, (-.022, .022, .02, .085, -.18, .07)), ("madeira", MAD, (-.022, .022, .03, .078, -.38, -.18)),
        ("metal", CINZA, (-.009, .009, .048, .066, -.56, -.38)), ("metal", ESCURO, (-.013, .013, .044, .07, -.6, -.55)), ("madeira", MAD, (-.017, .017, -.03, .065, .07, .3)),
        ("metal", ESCURO, (-.004, .004, .066, .105, -.5, -.49)), ("metal", MIRA, (-.003, .003, .1, .108, -.5, -.49)),
        ("metal", ESCURO, (-.013, -.005, .085, .106, .0, .012)), ("metal", ESCURO, (.005, .013, .085, .106, .0, .012))],
        [("metal", CLARO, (.022, .036, .06, .072, -.06, -.035))],
        [("metal", CINZA, (-.013, .013, -.09, .025, -.125, -.07)), ("metal", CINZA, (-.013, .013, -.13, -.08, -.15, -.095))], (0, .03, -.29), (0, .057, -.62))


def rifle():
    longa("rifle", [CABO, ("madeira", MAD, (-.02, .02, .0, .05, -.34, .08)), ("metal", ESCURO, (-.016, .016, .045, .078, -.2, .07)), ("metal", CINZA, (-.009, .009, .05, .068, -.72, -.2)),
        ("madeira", MAD, (-.02, .02, -.05, .05, .08, .34)), ("metal", ESCURO, (-.016, .016, .095, .127, -.12, .06)), ("metal", ESCURO, (-.021, .021, .09, .132, -.17, -.12)),
        ("liso", (.4, .6, .9), (-.017, .017, .094, .128, -.172, -.17)), ("metal", ESCURO, (-.006, .006, .075, .098, -.08, -.06)), ("metal", ESCURO, (-.006, .006, .075, .098, .02, .04))],
        [("metal", CLARO, (.014, .05, .055, .067, .03, .043))],
        [("metal", CINZA, (-.011, .011, -.03, .01, -.11, -.05))], (0, .0, -.27), (0, .059, -.74))


def faca():
    longa("faca", [("madeira", (.5, .4, .36), (-.013, .013, -.02, .02, -.04, .08)), ("metal", ESCURO, (-.018, .018, -.028, .03, -.052, -.04))],
        [("metal", (1.0, 1.0, 1.05), (-.003, .003, -.016, .022, -.25, -.052)), ("metal", (1.2, 1.2, 1.25), (-.002, .002, -.02, -.016, -.23, -.052))],
        [("metal", ESCURO, (-.002, .002, -.002, .002, .0, .004))], (-.22, -.12, .1), (0, 0, -.25))


pistola()
submetralhadora()
escopeta()
fuzil()
rifle()
faca()
boneco()
