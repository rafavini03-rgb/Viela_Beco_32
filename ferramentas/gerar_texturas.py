"""Texturas de pixel art, geradas por codigo. 32 pixels por metro."""
import math, os, struct, zlib
import numpy as np

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "viela--beco-32", "texturas")
os.makedirs(SAIDA, exist_ok=True)


def rng(s):
    return np.random.default_rng(s)


def salvar(nome, img):
    img = np.clip(img, 0, 255).astype(np.uint8)
    h, w, c = img.shape
    bruto = b"".join(b"\0" + img[y].tobytes() for y in range(h))
    def bloco(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(os.path.join(SAIDA, nome + ".png"), "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + bloco(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6 if c == 4 else 2, 0, 0, 0))
                + bloco(b"IDAT", zlib.compress(bruto, 9)) + bloco(b"IEND", b""))


def base(w, h, cor, ruido=8, semente=0, passo=4):
    """Cor com ruido em blocos, quantizado para parecer pintado a mao."""
    r = rng(semente)
    n = r.normal(0, 1, (h, w))
    g = np.kron(r.normal(0, 1, (h // 8, w // 8)), np.ones((8, 8)))[:h, :w]
    v = np.round((n * 0.6 + g * 0.6) * ruido / passo) * passo
    return np.array(cor, float)[None, None] + v[..., None]


def ret(img, x, y, w, h, cor):
    img[max(y, 0):y + h, max(x, 0):x + w, :3] = cor


def manchas(img, n, cor, forca, semente, tam=(2, 7)):
    r = rng(semente)
    h, w = img.shape[:2]
    for _ in range(n):
        x, y = r.integers(0, w), r.integers(0, h)
        a, b = r.integers(tam[0], tam[1], 2)
        for dy in range(b):
            for dx in range(a):
                if r.random() < 0.75:
                    p = img[(y + dy) % h, (x + dx) % w]
                    p[:3] = p[:3] * (1 - forca) + np.array(cor) * forca


def tijolo():
    img = base(64, 64, (150, 142, 132), 6, 1)
    r = rng(2)
    for fila in range(8):
        y = fila * 8
        for i in range(-1, 5):
            x = i * 16 + (8 if fila % 2 else 0)
            d = r.integers(-14, 15)
            cor = np.array((186 + d, 92 + d * 0.7, 56 + d * 0.5))
            x0, x1 = max(x, 0), min(x + 15, 64)
            if x1 <= x0:
                continue
            img[y:y + 7, x0:x1] = cor + r.normal(0, 5, (7, x1 - x0, 1))
            img[y, x0:x1] += 16
            img[y + 6, x0:x1] -= 22
            for f in (2, 4):
                img[y + f, x0:x1] -= 12
    manchas(img, 8, (150, 142, 132), 0.6, 3)
    salvar("tijolo", img)


def reboco():
    img = base(64, 64, (206, 202, 194), 6, 4)
    manchas(img, 14, (150, 140, 126), 0.35, 5, (3, 12))
    r = rng(6)
    for _ in range(3):
        x, y = r.integers(4, 60), r.integers(0, 30)
        for _ in range(26):
            img[y % 64, x % 64] -= 62
            x += r.integers(-1, 2)
            y += 1
    salvar("reboco", img)


def concreto():
    img = base(64, 64, (138, 136, 130), 7, 7)
    manchas(img, 18, (104, 102, 98), 0.45, 8, (3, 11))
    salvar("concreto", img)


def cimento():
    img = base(64, 64, (118, 114, 108), 8, 9)
    manchas(img, 20, (84, 82, 80), 0.5, 10, (3, 13))
    img[::32] -= 34
    img[:, ::32] -= 34
    r = rng(11)
    for _ in range(46):
        img[r.integers(0, 64), r.integers(0, 64)] += 34
    salvar("cimento", img)


def terra():
    img = base(64, 64, (122, 86, 58), 10, 12)
    manchas(img, 26, (92, 62, 42), 0.5, 13, (2, 9))
    r = rng(14)
    for _ in range(40):
        x, y = r.integers(0, 63, 2)
        img[y, x:x + 2] = (150, 136, 116)
    manchas(img, 5, (72, 96, 48), 0.6, 15, (2, 6))
    salvar("terra", img)


def telha():
    img = base(64, 64, (150, 154, 156), 5, 16)
    for x in range(64):
        img[:, x] += (18, 8, -12, -36, -26, -6, 8, 16)[x % 8]
    manchas(img, 12, (138, 74, 40), 0.55, 17, (2, 9))
    img[::32] -= 30
    salvar("telha", img)


def madeira():
    img = base(64, 64, (136, 96, 60), 6, 18)
    r = rng(19)
    for t in range(8):
        img[:, t * 8:t * 8 + 8] += r.integers(-14, 15)
        img[:, t * 8] -= 46
        for _ in range(5):
            y, c = r.integers(0, 60), r.integers(6, 20)
            img[y:y + c, t * 8 + r.integers(2, 7)] -= 18
    salvar("madeira", img)


def liso():
    img = base(32, 32, (224, 224, 224), 5, 20)
    salvar("liso", img)


def metal():
    img = base(32, 32, (120, 122, 128), 6, 21)
    manchas(img, 5, (120, 70, 44), 0.5, 22)
    salvar("metal", img)


def porta():
    img = base(32, 64, (150, 156, 160), 4, 23)
    img[:, :2] -= 50; img[:, -2:] -= 50; img[:2] -= 50
    for y in range(6, 58, 5):
        img[y, 4:28] -= 44
        img[y + 1, 4:28] += 16
    ret(img, 25, 33, 3, 5, (220, 200, 120))
    manchas(img, 5, (130, 78, 44), 0.5, 24)
    salvar("porta", img)


def janela(nome, vidro, seed):
    img = base(32, 32, (120, 118, 116), 4, seed)
    r = rng(seed)
    ret(img, 3, 3, 26, 26, vidro)
    if nome == "janela_acesa":
        for y in range(3, 29):
            img[y, 3:29] = np.array(vidro) * (1.0 - 0.012 * (y - 3))
        ret(img, 4, 3, 7, 24, (206, 104, 70)); ret(img, 21, 3, 7, 24, (206, 104, 70))
        for x in (6, 9, 23, 26):
            img[3:27, x] -= 30
    else:
        for i in range(9):
            img[20 - i, 6 + i] += 40
    ret(img, 15, 3, 2, 26, (84, 82, 82))
    for x in range(5, 29, 5):
        ret(img, x, 3, 1, 26, (52, 50, 52))
    ret(img, 3, 15, 26, 1, (52, 50, 52))
    ret(img, 0, 29, 32, 3, (148, 144, 138))
    salvar(nome, img)


def fachada():
    """Casas distantes do morro: parede com janelinhas acesas."""
    img = base(64, 64, (74, 62, 62), 6, 30)
    r = rng(31)
    for j in range(4):
        for i in range(4):
            x, y = i * 16 + 4 + r.integers(0, 4), j * 16 + 4
            cor = [(255, 206, 120), (255, 234, 180), (170, 214, 255), (36, 34, 44), (36, 34, 44)][r.integers(0, 5)]
            ret(img, x, y, 5, 5, cor)
        img[j * 16 + 15] -= 24
    salvar("fachada", img)


FONTE = {
    "A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110",
    "E": "111100110100111", "H": "101101111101101", "I": "111010010010111", "N": "110101101101101",
    "V": "101101101101010", "O": "111101101101111", "R": "110101110101101", "G": "011100101101011",
    "S": "011100010001110", "T": "111010010010010", "L": "100100100100111", "3": "111001011001111",
    "2": "111001111100111", " ": "0" * 15, "J": "001001001101010",
}


def escrever(img, txt, x, y, cor, e=1):
    for c in txt:
        for i, b in enumerate(FONTE[c]):
            if b == "1":
                ret(img, x + (i % 3) * e, y + (i // 3) * e, e, e, cor)
        x += 4 * e


def placas():
    img = base(128, 32, (30, 96, 72), 4, 40)
    ret(img, 0, 0, 128, 2, (244, 208, 92)); ret(img, 0, 30, 128, 2, (244, 208, 92))
    escrever(img, "VENDINHA", 16, 5, (250, 238, 200), 3)
    escrever(img, "DA NEIDE", 32, 22, (244, 208, 92), 1)
    escrever(img, "GELO", 76, 22, (170, 224, 250), 1)
    salvar("placa_vendinha", img)
    img = base(64, 32, (28, 62, 130), 4, 41)
    ret(img, 1, 1, 62, 1, (230, 230, 230)); ret(img, 1, 30, 62, 1, (230, 230, 230))
    escrever(img, "BECO", 17, 5, (240, 240, 240), 2)
    escrever(img, "32", 25, 18, (240, 240, 240), 2)
    salvar("placa_beco", img)


def prateleira():
    img = base(64, 64, (70, 52, 40), 4, 42)
    r = rng(43)
    cores = [(210, 60, 50), (240, 200, 70), (60, 130, 200), (240, 240, 230), (70, 170, 90), (230, 130, 50)]
    for f in range(4):
        x = 2
        while x < 58:
            w, h = r.integers(3, 7), r.integers(6, 13)
            c = np.array(cores[r.integers(0, 6)])
            ret(img, x, f * 16 + 14 - h, w, h, c)
            ret(img, x, f * 16 + 14 - h // 2, w, 2, c * 0.6 + 90)
            x += w + 1
        ret(img, 0, f * 16 + 14, 64, 2, (120, 88, 60))
    salvar("prateleira", img)


def grafite():
    """Mural abstrato com pipas, um desenho comum nos becos."""
    img = base(128, 64, (54, 70, 120), 5, 44)
    r = rng(45)
    for x in range(128):
        a = int(14 + 6 * np.sin(x / 9.0))
        img[64 - a:, x] = (232, 120, 70)
        img[64 - a // 2:, x] = (250, 190, 80)
    for cx, cy, t, c in ((26, 20, 11, (240, 70, 80)), (66, 14, 8, (250, 220, 90)), (102, 24, 12, (80, 210, 170))):
        for dy in range(-t, t + 1):
            w = t - abs(dy)
            ret(img, cx - w, cy + dy, w * 2 + 1, 1, c)
            img[cy + dy, cx] = (250, 250, 250)
        x, y = cx, cy + t
        for i in range(14):
            ret(img, x, y + i, 2, 1, (250, 250, 250))
            x += r.integers(-1, 2)
    salvar("grafite", img)


def rosto():
    img = base(32, 32, (224, 224, 224), 3, 46)
    ret(img, 0, 0, 32, 9, (56, 48, 46))
    ret(img, 0, 9, 3, 8, (56, 48, 46)); ret(img, 29, 9, 3, 8, (56, 48, 46))
    for x in (7, 20):
        ret(img, x, 14, 5, 3, (250, 250, 250)); ret(img, x + 2, 14, 2, 3, (24, 20, 20))
        ret(img, x, 11, 5, 1, (56, 48, 46))
    ret(img, 14, 17, 4, 4, (186, 186, 186))
    ret(img, 11, 25, 10, 1, (120, 80, 80))
    salvar("rosto", img)


def camisa():
    img = base(32, 32, (224, 224, 224), 5, 47)
    ret(img, 0, 13, 32, 3, (250, 250, 250)); ret(img, 0, 18, 32, 2, (120, 120, 120))
    ret(img, 0, 29, 32, 3, (70, 70, 76))
    salvar("camisa", img)


def grama():
    img = base(64, 64, (74, 98, 54), 8, 70)
    manchas(img, 22, (52, 74, 40), 0.55, 71, (3, 10)); manchas(img, 8, (110, 82, 54), 0.5, 72, (3, 9))
    r = rng(73)
    for _ in range(150):
        x, y = r.integers(0, 64), r.integers(0, 61)
        img[y:y + 3, x] = np.array((108, 134, 66)) + r.integers(-16, 17)
    salvar("grama", img)


ATLAS = np.zeros((128, 128, 4))  # todas as folhas em uma imagem, para o jogo desenhar de uma vez
def no_atlas(img, x, y):
    ATLAS[y:y + img.shape[0], x:x + img.shape[1]] = img


def folhagem(onde, w, h, forma, cores, n, semente, folha=(2, 5)):
    """Folhas pintadas sobre fundo transparente. forma(x, y) de 0 a 1 diz onde pode haver folha."""
    r = rng(semente); img = np.zeros((h, w, 4)); img[..., :3] = cores[0]
    for i in range(n):
        x, y = r.random(), r.random()
        if not forma(x, y): continue
        c = np.array(cores[min(len(cores) - 1, int(len(cores) * i / n))]) + r.integers(-10, 11)
        a, b = r.integers(folha[0], folha[1], 2); px, py = int(x * w), int(y * h)
        for dy in range(b):
            for dx in range(a):
                X, Y = px + dx, py + dy
                if X < w and Y < h and r.random() < .85: img[Y, X] = (*(c * (1.1 - .25 * dy / b)), 255)
    no_atlas(img, *onde)


def plantas():
    verdes = [(34, 56, 32), (48, 82, 40), (70, 112, 50), (104, 146, 62)]
    folhagem((0, 0), 64, 64, lambda x, y: ((x - .5) / .46) ** 2 + ((y - .48) / .44) ** 2 < 1 - .25 * abs(math.sin(x * 19 + y * 7)), verdes, 900, 80, (3, 7))
    folhagem((64, 0), 64, 48, lambda x, y: y > .12 + .75 * abs(x - .5) ** 1.5 * 2 + .12 * math.sin(x * 23), verdes, 700, 81, (3, 6))
    folhagem((0, 64), 32, 64, lambda x, y: y < .5 + .45 * abs(math.sin(x * 11 + 1)), verdes, 420, 82, (2, 5))
    r = rng(83); img = np.zeros((32, 48, 4)); img[..., :3] = verdes[1]   # mato: laminas que saem do chao
    for i in range(46):
        x, inc, alt = r.uniform(3, 45), r.uniform(-.45, .45), int(r.integers(9, 31))
        c = np.array(verdes[r.integers(1, 4)])
        for k in range(alt):
            X = int(x + inc * k * k / alt)
            if 0 <= X < 48: img[31 - k, X:X + (2 if k < alt * .5 else 1)] = (*(c * (.7 + .5 * k / alt)), 255)
    no_atlas(img, 64, 48)
    img = np.zeros((64, 16, 4)); img[..., :3] = verdes[2]   # folha de bananeira
    for y in range(64):
        m = 7.5 * min(1, (63 - y) / 12 + .25, y / 14 + .15)
        for x in range(16):
            if abs(x - 7.5) < m and not (y % 9 == 0 and abs(x - 7.5) > 2):
                img[y, x] = (*(np.array(verdes[3 if abs(x - 7.5) < 1 else 2]) * (1 - .12 * (y % 3))), 255)
    no_atlas(img, 32, 64)
    salvar("folhas", ATLAS)
    img = np.zeros((64, 64, 4)); img[..., :3] = (120, 126, 130)   # tela de alambrado
    for y in range(64):
        for x in range(64):
            if (x + y) % 16 == 0 or (x - y) % 16 == 0: img[y, x, 3] = 255
    img[:2, :, 3] = 255
    salvar("alambrado", img)


def icones():
    img = np.zeros((16, 16, 4))
    for y in range(16):
        for x in range(16):
            d = ((x - 7.5) ** 2 + (y - 7.5) ** 2) ** 0.5
            if d < 7.5:
                img[y, x] = (255, 255, 255, 255 if d < 3 else 190 if d < 5.2 else 90)
    salvar("brilho", img)


for f in (tijolo, reboco, concreto, cimento, terra, telha, madeira, liso, metal, porta, fachada, placas,
          prateleira, grafite, rosto, camisa, icones, grama, plantas):
    f()
janela("janela_acesa", (255, 214, 130), 25)
janela("janela_apagada", (44, 52, 66), 26)
print("TEXTURAS OK", len(os.listdir(SAIDA)))


def icone():
    """Icone do jogo: beco a noite, com escadaria e poste. 64 px ampliado para 512."""
    img = base(64, 64, (22, 18, 46), 3, 60)
    r = rng(61)
    for _ in range(26):
        img[r.integers(0, 26), r.integers(0, 64)] = (200, 200, 230)
    for i in range(12):  # morro com janelas
        x, y = i * 6 - 2, 20 + r.integers(-3, 4)
        ret(img, x, y, 7, 44, (58 + r.integers(0, 16), 44, 74))
        for j in range(3):
            if r.random() < .8: ret(img, x + 2, y + 3 + j * 5, 2, 2, (255, 206, 110))
    for x in range(22):  # paredes em perspectiva
        topo = 8 + int(x * .75)
        img[topo:, x] = np.array((224, 104, 84)) * (0.55 + 0.02 * x)
        img[topo:, 63 - x] = np.array((236, 164, 70)) * (0.6 + 0.02 * x)
    for y in range(31, 64):  # escada
        m = int((63 - y) * .66)
        c = 150 if (y // 4) % 2 else 92
        ret(img, m, y, 64 - 2 * m, 1, (c, c * .93, c * .86))
    ret(img, 40, 15, 14, 2, (30, 28, 34)); ret(img, 36, 14, 6, 4, (255, 240, 180))
    yy, xx = np.mgrid[0:64, 0:64]
    d = np.sqrt((xx - 39) ** 2 + (yy - 17) ** 2)
    img += np.clip(1 - d / 26, 0, 1)[..., None] ** 2 * np.array((120, 84, 24))
    ret(img, 5, 45, 54, 16, (24, 54, 118)); ret(img, 6, 46, 52, 1, (235, 235, 235)); ret(img, 6, 59, 52, 1, (235, 235, 235))
    escrever(img, "VIELA", 13, 49, (245, 240, 225), 2)
    salvar("../icone", np.kron(img, np.ones((8, 8, 1))))


icone()
