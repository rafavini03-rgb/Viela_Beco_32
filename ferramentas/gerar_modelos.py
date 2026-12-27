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


pistola()
boneco()
