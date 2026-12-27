"""Sons sintetizados por codigo, sem amostras de terceiros."""
import os, wave
import numpy as np

SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "viela--beco-32", "sons")
os.makedirs(SAIDA, exist_ok=True)
SR = 22050
R = np.random.default_rng(32)


def t(d):
    return np.arange(int(SR * d)) / SR


def ruido(d):
    return R.uniform(-1, 1, int(SR * d))


def filtro(x, lo=None, hi=None, circular=False):
    pad = 0 if circular else len(x)
    X = np.fft.rfft(np.concatenate([x, np.zeros(pad)]))
    f = np.fft.rfftfreq(len(x) + pad, 1 / SR)
    g = np.ones_like(f)
    if hi: g /= 1 + (f / hi) ** 4
    if lo: g *= 1 - 1 / (1 + (f / lo) ** 4)
    return np.fft.irfft(X * g, len(x) + pad)[:len(x)]


def env(n, queda, ataque=0.001):
    tt = np.arange(n) / SR
    return np.minimum(tt / ataque, 1) * np.exp(-tt / queda)


def somar(d, partes):
    y = np.zeros(int(SR * d))
    for ini, s in partes:
        i = int(ini * SR); n = min(len(s), len(y) - i)
        y[i:i + n] += s[:n]
    return y


def salvar(nome, x, pico=0.9, fim=True):
    x = x / (np.abs(x).max() + 1e-9) * pico
    if fim:
        n = min(200, len(x)); x[-n:] *= np.linspace(1, 0, n)
    x = np.round(x * 2047) / 2047  # 12 bits, com um pouco de grao
    with wave.open(os.path.join(SAIDA, nome + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def clique(f, q=0.012, d=0.06):
    n = ruido(d)
    return filtro(n, f * 0.6, f * 1.6) * env(len(n), q) * 3 + np.sin(2 * np.pi * f * t(d)) * env(len(n), q * 0.7) * 0.5


# Pistola: estalo, corpo grave e cauda com as reflexoes do beco
d = 0.75
estalo = ruido(d) * env(int(SR * d), 0.018)
corpo = np.sin(2 * np.pi * np.cumsum(60 + 170 * np.exp(-t(d) / 0.03)) / SR) * env(int(SR * d), 0.07)
cauda = filtro(ruido(d), 200, 1800) * env(int(SR * d), 0.16)
seco = np.tanh((estalo * 1.3 + corpo * 1.4 + cauda * 0.7) * 1.8)
eco = filtro(seco, 200, 1500)
salvar("pistola_tiro", somar(d, [(0, seco), (0.075, eco * 0.28), (0.14, eco * 0.18), (0.23, eco * 0.1)]))
salvar("pistola_seco", clique(2600), 0.5)
salvar("pistola_recarga", somar(1.3, [(0.05, clique(1500)), (0.12, clique(700, 0.03, 0.12)), (0.62, clique(900, 0.03, 0.12)),
                                      (0.66, clique(1900)), (1.02, clique(2300)), (1.1, clique(1300, 0.02, 0.1))]), 0.6)

x = ruido(0.25)
salvar("impacto_parede", filtro(x, 500, 5000) * env(len(x), 0.03) + filtro(x, 80, 400) * env(len(x), 0.05) * 2, 0.7)
salvar("impacto_metal", sum(np.sin(2 * np.pi * f * t(0.5)) * env(int(SR * 0.5), q) for f, q in
                            ((830, 0.12), (1370, 0.09), (2210, 0.06), (3470, 0.04))) + ruido(0.5) * env(int(SR * 0.5), 0.01) * 2, 0.6)
salvar("impacto_corpo", filtro(x, 60, 700) * env(len(x), 0.045), 0.8)
salvar("acerto", np.sin(2 * np.pi * 1250 * t(0.07)) * env(int(SR * 0.07), 0.02), 0.45)
salvar("dano", filtro(ruido(0.3), 90, 900) * env(int(SR * 0.3), 0.07) + np.sin(2 * np.pi * 85 * t(0.3)) * env(int(SR * 0.3), 0.09), 0.8)

# Lampada: pancada e cacos
cacos = [(0, ruido(0.05) * env(int(SR * 0.05), 0.012) * 1.5)]
for _ in range(26):
    f = R.uniform(2500, 7000)
    cacos.append((R.exponential(0.13), np.sin(2 * np.pi * f * t(0.09)) * env(int(SR * 0.09), R.uniform(0.008, 0.03)) * R.uniform(0.15, 0.6)))
salvar("lampada_quebra", somar(0.9, cacos), 0.75)


def tiro(nome, d, estalo_q, grave, grave_q, cauda_q, brilho, forca=1.8):
    n = int(SR * d)
    e = filtro(ruido(d), 100, brilho) * env(n, estalo_q)
    c = np.sin(2 * np.pi * np.cumsum(grave + grave * 2.6 * np.exp(-t(d) / 0.03)) / SR) * env(n, grave_q)
    q = filtro(ruido(d), 140, 1700) * env(n, cauda_q)
    s = np.tanh((e * 1.5 + c * 1.4 + q * 0.8) * forca)
    eco = filtro(s, 180, 1300)
    salvar(nome, somar(d, [(0, s), (0.08, eco * 0.3), (0.16, eco * 0.18), (0.27, eco * 0.1)]))


tiro("submetralhadora_tiro", 0.45, 0.014, 80, 0.045, 0.09, 8000)
tiro("escopeta_tiro", 1.1, 0.045, 42, 0.16, 0.26, 5000, 2.4)
tiro("fuzil_tiro", 0.8, 0.022, 55, 0.09, 0.2, 9000, 2.2)
tiro("rifle_tiro", 1.4, 0.03, 40, 0.15, 0.42, 10000, 2.6)
x2 = ruido(0.28)
salvar("faca_golpe", filtro(x2, 700, 3000) * np.sin(np.pi * t(0.28) / 0.28) ** 3, 0.5)
salvar("longa_recarga", somar(2.2, [(0.1, clique(1100, 0.02, 0.1)), (0.2, clique(500, 0.04, 0.15)), (1.05, clique(620, 0.04, 0.15)), (1.1, clique(1500)),
                                    (1.7, clique(1700, 0.02, 0.1)), (1.86, clique(1000, 0.03, 0.12))]), 0.6)
salvar("troca", somar(0.3, [(0, filtro(ruido(0.12), 300, 1500) * env(int(SR * 0.12), 0.04)), (0.13, clique(1500))]), 0.4)
nota0 = lambda f, d, q: (np.sin(2 * np.pi * f * t(d)) + 0.3 * np.sin(4 * np.pi * f * t(d))) * env(int(SR * d), q)
salvar("compra", somar(0.5, [(0, nota0(1320, 0.3, 0.08)), (0.09, nota0(1760, 0.4, 0.12)), (0, clique(3000) * 0.4)]), 0.5)
salvar("negado", somar(0.35, [(0, np.sign(nota0(170, 0.12, 0.3))), (0.16, np.sign(nota0(130, 0.16, 0.3)))]), 0.3)
fogos = []
for i in range(5):  # rojao distante: anuncia a onda
    fogos.append((0.12 + i * 0.17 + R.uniform(0, 0.05), filtro(ruido(0.5), 80, 1400) * env(int(SR * 0.5), 0.07)))
salvar("onda_comeca", somar(1.8, fogos), 0.7)
salvar("onda_termina", somar(1.2, [(i * 0.13, nota0(f, 0.6, 0.18)) for i, f in enumerate((440, 554, 659, 880))]), 0.45)
# Porta de casa: rangido curto e trinco; correndo, uma pancada
rang = np.sign(np.sin(2 * np.pi * np.cumsum(np.linspace(95, 190, int(SR * 0.35)) * (1 + 0.15 * np.sin(2 * np.pi * 11 * t(0.35)))) / SR))
S1, S2 = np.random.default_rng(5).uniform(-1, 1, int(SR * 0.45)), np.random.default_rng(6).uniform(-1, 1, int(SR * 0.45))
trinco = lambda f, x: filtro(x[:int(SR * 0.06)], f * 0.6, f * 1.6) * env(int(SR * 0.06), 0.012) * 3
salvar("porta_abre", somar(0.5, [(0, trinco(1400, S1)), (0.06, filtro(rang, 300, 2200) * np.sin(np.pi * t(0.35) / 0.35) * 0.5)]), 0.5)
salvar("porta_bate", somar(0.45, [(0, filtro(S1, 70, 900) * env(len(S1), 0.05) * 3 + np.sin(2 * np.pi * 95 * t(0.45)) * env(len(S1), 0.06)),
                                  (0.13, filtro(S2[:int(SR * 0.3)], 120, 2500) * env(int(SR * 0.3), 0.03) * 1.6)]), 0.85)
salvar("portao", somar(1.1, [(i * 0.05, clique(R.uniform(600, 1800), 0.03, 0.12) * R.uniform(0.4, 1)) for i in range(16)]), 0.6)


def voz(d, f0, f1, formas, ar=0.12):
    """Vogal sintetica: pulsos da garganta por dois filtros. Sem palavras."""
    n = int(SR * d)
    f = np.linspace(f0, f1, n) * (1 + 0.02 * np.sin(2 * np.pi * 6 * t(d)))
    s = 2 * ((np.cumsum(f) / SR) % 1) - 1 + ruido(d) * ar
    return sum(filtro(s, a * 0.8, a * 1.25) * g for a, g in formas) * np.sin(np.pi * np.linspace(0.02, 1, n) ** 0.5) ** 0.8


A, E_, O_ = ((750, 1), (1250, 0.7), (2600, 0.25)), ((480, 1), (1850, 0.6), (2600, 0.3)), ((480, 1), (850, 0.8), (2500, 0.12))
for i, (f, a, b) in enumerate(((150, E_, A), (125, O_, E_), (175, A, O_))):
    salvar(f"voz_alerta_{i}", somar(0.5, [(0, voz(0.18, f, f * 1.25, a)), (0.17, voz(0.28, f * 1.35, f * 0.95, b))]), 0.6)
    salvar(f"voz_morte_{i}", voz(0.55, f * 1.3, f * 0.6, A if i % 2 else O_, 0.4), 0.6)

# Passos: tres variacoes por piso
for i in range(3):
    n = int(SR * 0.2)
    a, b = ruido(0.2), ruido(0.2)
    salto = R.uniform(0.9, 1.1)
    salvar(f"passo_concreto_{i}", filtro(a, 150, 1500 * salto) * env(n, 0.022) + filtro(b, 900, 3500) * env(n, 0.012, 0.004) * 0.4, 0.6)
    salvar(f"passo_terra_{i}", filtro(a, 60, 600 * salto) * env(n, 0.04, 0.006) + filtro(b, 800, 2600) * env(n, 0.05, 0.02) * 0.25, 0.6)
    salvar(f"passo_metal_{i}", filtro(a, 200, 1800) * env(n, 0.02) + np.sin(2 * np.pi * 310 * salto * t(0.2)) * env(n, 0.05) * 0.6
           + np.sin(2 * np.pi * 740 * salto * t(0.2)) * env(n, 0.035) * 0.4, 0.6)
    salvar(f"passo_madeira_{i}", filtro(a, 100, 900) * env(n, 0.02) + np.sin(2 * np.pi * 150 * salto * t(0.2)) * env(n, 0.035), 0.6)

# Zumbido do poste: 60 Hz e harmonicos, em ciclo exato de 1 s
tt = t(1.0)
salvar("zumbido", sum(a * np.sin(2 * np.pi * f * tt) for f, a in ((120, 1), (240, 0.5), (360, 0.35), (600, 0.2), (1200, 0.08))), 0.5, False)

# Noite: vento, grilos, cachorro distante e radio abafado. O filtro circular deixa a emenda sem estalo
D = 24
n = SR * D
tt = np.arange(n) / SR
y = filtro(ruido(D), 60, 380, True) * (0.7 + 0.3 * np.sin(2 * np.pi * tt / 12)) * 0.5
y += np.sin(2 * np.pi * 4100 * tt) * (np.sin(2 * np.pi * 21 * tt) > 0.3) * (np.sin(2 * np.pi * tt * 0.75) > 0.35) * 0.012


def latido(f0):
    d = 0.2; tt = t(d)
    f = f0 * (1 + 0.5 * np.exp(-((tt - 0.05) / 0.05) ** 2))
    s = np.tanh(3 * np.sin(2 * np.pi * np.cumsum(f) / SR)) + ruido(d) * 0.4
    return filtro(s, 250, 1300) * np.sin(np.pi * tt / d) ** 0.7


partes = []
for ini, f0 in ((4.0, 330), (4.35, 340), (4.9, 325), (13.2, 240), (13.6, 245), (19.5, 330), (19.85, 335)):
    partes += [(ini, latido(f0) * 0.1), (ini + 0.17, latido(f0) * 0.035)]
y += somar(D, partes)
nota = lambda m: 440 * 2 ** ((m - 69) / 12)
passo = 0.375  # 64 passos em 24 s
radio = []
melodia = [69, 72, 76, 74, 72, 69, 67, 0, 65, 69, 72, 71, 69, 67, 64, 0]
baixo = [45, 45, 52, 45, 41, 41, 48, 41, 43, 43, 50, 43, 40, 40, 47, 40]
for i in range(64):
    m = melodia[i % 16] if i // 16 != 3 else 0
    if m:
        radio.append((i * passo, np.sign(np.sin(2 * np.pi * nota(m) * t(0.3))) * env(int(SR * 0.3), 0.12, 0.01) * 0.5))
    radio.append((i * passo, np.sin(2 * np.pi * nota(baixo[i // 4]) * t(0.3)) * env(int(SR * 0.3), 0.15, 0.01)))
    if i % 2:
        radio.append((i * passo, filtro(ruido(0.05), 2000) * env(int(SR * 0.05), 0.012) * 0.6))
y += filtro(somar(D, radio), 300, 900, True) * 0.055
salvar("ambiente_noite", y, 0.6, False)
salvar("energia_cai", somar(1.0, [(0, clique(900, 0.03, 0.12)), (0.03, np.sin(2 * np.pi * np.cumsum(np.linspace(120, 35, int(SR * 0.9))) / SR) * env(int(SR * 0.9), 0.3))]), 0.7)
salvar("energia_volta", somar(0.7, [(0, clique(1300, 0.03, 0.12)), (0.05, np.sign(np.sin(2 * np.pi * 120 * t(0.6))) * env(int(SR * 0.6), 0.12) * 0.4)]), 0.6)
print("SONS OK", len(os.listdir(SAIDA)))
