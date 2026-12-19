#!/usr/bin/env python3
"""Gera TODOS os sons do VolleyTrainner por síntese (nada gravado, nada de terceiros).

Uso:  python3 tools/gerar_sons.py            -> escreve assets/sons/*.wav
      python3 tools/gerar_sons.py --analise  -> também imprime duração, pico, RMS e centroide

Saída: WAV 16 bits mono 44,1 kHz. Para caber no orçamento (~3 MB), sons sem agudos (voz, queda,
ponto perdido) saem em 22,05 kHz e o ambiente em 16 kHz — o Godot converte na hora de tocar.
Determinístico: cada arquivo usa uma semente fixa derivada do nome.
Licença dos sons gerados: CC0 (domínio público). Requer numpy e scipy.
"""
import os
import sys
import wave
import struct
import zlib

import numpy as np
from scipy import signal

TAXA = 44100
PASTA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sons")


# ---------------------------------------------------------------- utilitários
def rng_para(nome):
    """Gerador aleatório com semente fixa a partir do nome do arquivo."""
    return np.random.default_rng(zlib.crc32(nome.encode()))


def tempo(dur, taxa=TAXA):
    return np.arange(int(dur * taxa)) / taxa


def env_exp(t, tau, ataque=0.001):
    """Envelope: subida linear curta + queda exponencial."""
    sobe = np.clip(t / max(ataque, 1e-6), 0, 1)
    return sobe * np.exp(-np.maximum(t - ataque, 0) / tau)


def filtro(x, tipo, freq, ordem=2, taxa=TAXA):
    sos = signal.butter(ordem, freq, btype=tipo, fs=taxa, output="sos")
    return signal.sosfilt(sos, x)


def ruido(n, r):
    return r.standard_normal(n)


def seno_varredura(t, f0, f1, tau_f):
    """Seno cuja frequência cai de f0 para f1 (queda exponencial com constante tau_f)."""
    f = f1 + (f0 - f1) * np.exp(-t / tau_f)
    return np.sin(2 * np.pi * np.cumsum(f) / TAXA)


def atraso(x, seg, taxa=TAXA):
    n = int(seg * taxa)
    return np.concatenate([np.zeros(n), x])[: len(x)]


def bordas(x, entrada=0.0005, saida=0.01, taxa=TAXA):
    """Fade-in/out curtinhos para não estalar."""
    x = x.copy()
    ni, ns = max(1, int(entrada * taxa)), max(1, int(saida * taxa))
    x[:ni] *= np.linspace(0, 1, ni)
    x[-ns:] *= np.linspace(1, 0, ns)
    return x


def aparar(x, limiar=0.004, taxa=TAXA):
    """Corta o silêncio do fim (abaixo de ~-48 dB do pico) e faz um fade curto."""
    m = np.max(np.abs(x))
    acima = np.nonzero(np.abs(x) > m * limiar)[0]
    if len(acima) == 0:
        return x
    fim = min(len(x), acima[-1] + int(0.004 * taxa))
    return bordas(x[:fim], 0.0005, min(0.015, fim / taxa / 4), taxa)


def normalizar(x, pico):
    m = np.max(np.abs(x))
    return x if m == 0 else x * (pico / m)


def ressonador(x, freq, banda, taxa=TAXA):
    """Ressonador de 2ª ordem (formante): pico em freq com largura banda (Hz)."""
    r = np.exp(-np.pi * banda / taxa)
    th = 2 * np.pi * freq / taxa
    a = [1.0, -2 * r * np.cos(th), r * r]
    b = [1 - r]
    return signal.lfilter(b, a, x)


def modos(t, r, lista):
    """Soma de modos amortecidos [(freq, tau, amp)] com leve desafinação aleatória."""
    s = np.zeros_like(t)
    for f, tau, amp in lista:
        f *= 1 + r.uniform(-0.04, 0.04)
        s += amp * np.sin(2 * np.pi * f * t + r.uniform(0, 6.28)) * np.exp(-t / tau)
    return s


def espaco(x, r, molhado, taxa=TAXA):
    """Quadra ao ar livre entre prédios: ecos curtos das paredes (slap) + cauda difusa curta.
    'molhado' 0–1 = quanto do som refletido entra. Deixa o contato com 'lugar' em vez de seco."""
    n_cauda = int(0.38 * taxa)
    y = np.concatenate([x, np.zeros(n_cauda)])
    ecos = np.zeros_like(y)
    for seg, ganho in ((0.021, 0.42), (0.037, 0.3), (0.058, 0.22), (0.083, 0.14)):
        ecos += ganho * atraso(y, seg + r.uniform(-0.002, 0.002), taxa)
    ecos = filtro(ecos, "lowpass", 4200, taxa=taxa)
    t = tempo(0.36, taxa)
    ir = r.standard_normal(len(t)) * np.exp(-t / 0.085) * np.clip(t / 0.006, 0, 1)
    ir = filtro(ir, "lowpass", 5200, taxa=taxa)
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    cauda = signal.fftconvolve(y, ir)[: len(y)]
    return y + molhado * (0.6 * ecos + 0.55 * cauda)


def chiado_ar(r, dur, f0, f1, taxa=TAXA):
    """'Fffff' da bola cortando o ar logo depois de uma batida forte (passa rápido pelo ouvido)."""
    t = tempo(dur, taxa)
    x = ruido(len(t), r)
    # Filtro que varre de f0 a f1 (efeito de passagem), em blocos curtos.
    saida = np.zeros_like(x)
    bloco = 512
    for i in range(0, len(x), bloco):
        f = f0 + (f1 - f0) * (i / len(x))
        saida[i:i + bloco] = filtro(x[i:i + bloco + 64], "bandpass", [f * 0.7, f * 1.4], taxa=taxa)[: len(x[i:i + bloco])]
    env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 2
    return saida * env


# ------------------------------------------------------------------- contatos
def impacto_mao(r, dur, corpo_hz, brilho_hz, tau_estalo, tau_corpo, peso_estalo, peso_corpo):
    """Base de todo contato mão/braço com a bola: estalo de pele + 'tum' do ar da bola."""
    t = tempo(dur)
    n = len(t)
    estalo = filtro(ruido(n, r), "bandpass", [brilho_hz * 0.35, min(brilho_hz * 2.2, 18000)])
    estalo *= env_exp(t, tau_estalo, 0.0004)
    corpo = seno_varredura(t, corpo_hz * 1.6, corpo_hz, 0.01) * env_exp(t, tau_corpo, 0.0015)
    casca = modos(t, r, [(corpo_hz * 2.7, tau_corpo * 0.6, 0.25), (corpo_hz * 4.1, tau_corpo * 0.4, 0.12)])
    return peso_estalo * estalo + peso_corpo * (corpo + casca)


def manchete(r):
    # Antebraço: pancada abafada e grave, pouco agudo.
    x = impacto_mao(r, 0.28, r.uniform(120, 150), 900, 0.006, 0.045, 0.45, 1.0)
    x = filtro(x, "lowpass", 2200)
    return normalizar(x, 0.72)


def toque(r):
    # Levantamento: dois toques suaves dos dedos, quase juntos.
    t = tempo(0.16)
    x = np.zeros_like(t)
    for k, dt in enumerate([0.0, r.uniform(0.012, 0.022)]):
        tap = filtro(ruido(len(t), r), "bandpass", [700, 2600]) * env_exp(t, 0.007, 0.0008)
        tap += 0.6 * seno_varredura(t, 420, 280, 0.008) * env_exp(t, 0.02, 0.001)
        x += atraso(tap, dt) * (1.0 if k == 0 else r.uniform(0.6, 0.85))
    return normalizar(x, 0.42)


def ataque(r):
    # Cortada: tapa seco e forte + 'crack' agudo + corpo da bola.
    x = impacto_mao(r, 0.32, r.uniform(170, 210), 3500, 0.005, 0.055, 1.0, 1.1)
    t = tempo(0.32)
    crack = filtro(ruido(len(t), r), "highpass", 3000) * env_exp(t, 0.0015, 0.0002)
    x += 0.45 * crack
    return normalizar(x, 0.97)


def saque_flutuante(r):
    # Saque flutuante: mão firme, sem giro — tapa firme, médio-brilhante.
    x = impacto_mao(r, 0.3, r.uniform(160, 190), 2600, 0.005, 0.05, 1.0, 0.85)
    return normalizar(x, 0.85)


def saque_por_baixo(r):
    # Saque por baixo: punho/palma, mais macio.
    x = impacto_mao(r, 0.26, r.uniform(140, 165), 1400, 0.006, 0.045, 0.6, 1.0)
    x = filtro(x, "lowpass", 3000)
    return normalizar(x, 0.6)


def bloqueio(r):
    # Bloqueio: duas mãos batem quase juntas (tapa duplo).
    a = impacto_mao(r, 0.3, r.uniform(170, 200), 2800, 0.004, 0.04, 1.1, 0.8)
    b = impacto_mao(r, 0.3, r.uniform(160, 195), 2400, 0.004, 0.04, 1.0, 0.7)
    x = a + r.uniform(0.6, 0.9) * atraso(b, r.uniform(0.008, 0.02))
    return normalizar(x, 0.9)


# ---------------------------------------------------------- quadra e ambiente
def quique_concreto(r):
    # Bola no concreto: 'tum' oco + ressonância curta da câmara de ar.
    t = tempo(0.3)
    n = len(t)
    clique = filtro(ruido(n, r), "bandpass", [1500, 7000]) * env_exp(t, 0.002, 0.0003)
    tum = seno_varredura(t, 320, r.uniform(190, 230), 0.006) * env_exp(t, 0.03, 0.001)
    oco = modos(t, r, [(560, 0.06, 0.35), (890, 0.04, 0.2), (1340, 0.025, 0.1)])
    x = 0.6 * clique + tum + oco
    return normalizar(x, 0.8)


def bola_rede(r):
    # Bola na rede: chiado da malha + chacoalhar dos fios + baque grave da rede.
    t = tempo(0.45)
    n = len(t)
    sw = filtro(ruido(n, r), "bandpass", [1800, 7000])
    env = (t / 0.03).clip(0, 1) * np.exp(-t / 0.13)
    chacoalho = 0.6 + 0.4 * np.sign(np.sin(2 * np.pi * r.uniform(28, 45) * t + r.uniform(0, 6)))
    chacoalho = filtro(chacoalho, "lowpass", 300)
    baque = seno_varredura(t, 160, 90, 0.02) * env_exp(t, 0.06, 0.003)
    x = sw * env * chacoalho + 0.8 * baque
    return normalizar(x, 0.65)


def antena(r):
    # Antena (fibra/plástico): 'tic' leve com ressonância curta.
    t = tempo(0.13)
    n = len(t)
    clique = filtro(ruido(n, r), "bandpass", [2000, 6000]) * env_exp(t, 0.0012, 0.0002)
    tubo = modos(t, r, [(1750, 0.025, 0.5), (3900, 0.012, 0.25), (6100, 0.008, 0.1)])
    return normalizar(clique + tubo, 0.5)


def passos(r):
    # Tênis no concreto: arrasto curto e macio + calcanhar grave bem leve.
    dur = r.uniform(0.11, 0.16)
    t = tempo(dur)
    n = len(t)
    arrasto = filtro(ruido(n, r), "bandpass", [r.uniform(600, 900), r.uniform(3500, 5000)])
    env = (t / 0.012).clip(0, 1) * np.exp(-t / r.uniform(0.025, 0.045))
    calc = seno_varredura(t, 110, 70, 0.01) * env_exp(t, 0.02, 0.002)
    return normalizar(arrasto * env + 0.7 * calc, 0.3)


def peixinho_queda(r):
    # Peixinho: corpo cai (baque grave) e escorrega no chão (arrasto que some).
    t = tempo(0.65)
    n = len(t)
    baque = seno_varredura(t, 130, 60, 0.02) * env_exp(t, 0.07, 0.003)
    baque += 0.5 * filtro(ruido(n, r), "lowpass", 500) * env_exp(t, 0.03, 0.002)
    desl = filtro(ruido(n, r), "bandpass", [300, 1800])
    t0 = r.uniform(0.03, 0.06)
    env = ((t - t0) / 0.04).clip(0, 1) * np.exp(-np.maximum(t - t0, 0) / 0.18)
    desl *= env * (0.7 + 0.3 * filtro(r.standard_normal(n), "lowpass", 25) * 3)
    return normalizar(baque + 0.45 * desl, 0.7)


def apito(r, dur):
    """Apito de árbitro com bolinha: dois tons próximos (batimento) + trinado da bolinha + sopro."""
    t = tempo(dur)
    n = len(t)
    trin_hz = r.uniform(26, 34)  # bolinha girando
    trin = np.sin(2 * np.pi * trin_hz * t)
    f1 = r.uniform(2950, 3150) * (1 + 0.035 * trin)
    f2 = f1 * r.uniform(1.06, 1.08)  # segundo tom (batimento rugoso típico)
    fase1 = 2 * np.pi * np.cumsum(f1) / TAXA
    fase2 = 2 * np.pi * np.cumsum(f2) / TAXA
    am = 0.75 + 0.25 * trin
    tom = np.sin(fase1) + 0.55 * np.sin(fase2) + 0.12 * np.sin(2 * fase1)
    sopro = filtro(ruido(n, r), "bandpass", [2200, 5000]) * 0.18
    x = (tom * am + sopro)
    sobe = np.clip(t / 0.02, 0, 1)
    desce = np.clip((dur - t) / 0.06, 0, 1)
    return normalizar(x * sobe * desce, 0.6)


def ambiente(r):
    """Cidade ao entardecer, distante, em laço contínuo (16 kHz: só tem graves e médios)."""
    taxa = 16000
    dur, xf = 10.0, 1.5
    n = int((dur + xf) * taxa)
    t = np.arange(n) / taxa
    # Ronco do trânsito longe (ruído marrom filtrado, oscilando devagar).
    marrom = np.cumsum(r.standard_normal(n))
    marrom = filtro(marrom - np.mean(marrom), "bandpass", [35, 260], 2, taxa)
    marrom /= np.max(np.abs(marrom))
    lento = 0.75 + 0.25 * np.sin(2 * np.pi * t / 5.0 + 1.0)
    x = 0.55 * marrom * lento
    # Carros passando longe (inchaço de ruído médio), longe da emenda.
    for c in [2.2, 6.6]:
        env = np.exp(-((t - c) / 1.1) ** 2)
        x += 0.25 * filtro(r.standard_normal(n), "bandpass", [150, 900], 2, taxa) * env
    # Vento.
    vento = filtro(r.standard_normal(n), "bandpass", [250, 1200], 2, taxa)
    x += 0.10 * vento * (0.6 + 0.4 * np.sin(2 * np.pi * t / 5.0))
    # Cigarras bem baixinhas (chiado agudo pulsado).
    cig = filtro(r.standard_normal(n), "bandpass", [4200, 6500], 2, taxa)
    pulso = (0.5 + 0.5 * np.sin(2 * np.pi * 47 * t)) ** 3
    x += 0.035 * cig * pulso * (0.6 + 0.4 * np.sin(2 * np.pi * t / 10.0))
    # Passarinhos distantes (pios curtos de frequência descendente).
    for _ in range(7):
        c = r.uniform(0.5, dur - 0.5)
        for k in range(r.integers(2, 4)):
            ti = c + k * r.uniform(0.09, 0.14)
            dt = t - ti
            m = (dt >= 0) & (dt < 0.07)
            f = r.uniform(3200, 4200) - 9000 * dt[m]
            x[m] += 0.04 * np.sin(2 * np.pi * np.cumsum(f) / taxa) * np.sin(np.pi * dt[m] / 0.07)
    # Emenda sem costura: o fim (extra) é misturado no começo com potência constante.
    corpo = x[: int(dur * taxa)].copy()
    cauda = x[int(dur * taxa):]
    k = len(cauda)
    a = np.sqrt(np.linspace(0, 1, k))
    corpo[:k] = corpo[:k] * a + cauda * np.sqrt(1 - a ** 2)
    return normalizar(corpo, 0.22), taxa


# ------------------------------------------------------------------------ voz
def voz(r, f0_base, partes, aspiracao=0.06, escala_formantes=1.0):
    """Síntese por formantes (estilo Klatt simplificado).

    partes: lista de (duracao, [F1,F2,F3], [B1,B2,B3], amplitude, nasal).
    O pulso glotal passa por 3 ressonadores cujas frequências variam em blocos de 4 ms.
    """
    durs = [p[0] for p in partes]
    tot = sum(durs)
    t = tempo(tot)
    n = len(t)
    # Contorno de altura de um grito curto: sobe no 'MI' e cai no 'NHA'.
    pos = t / tot
    f0 = f0_base * (1.0 + 0.18 * np.sin(np.pi * np.clip(pos * 1.6, 0, 1)) - 0.22 * np.clip(pos - 0.55, 0, 1) / 0.45)
    f0 *= 1 + 0.012 * np.sin(2 * np.pi * 5.5 * t) + 0.004 * r.standard_normal(n)
    fase = np.cumsum(f0) / TAXA
    serra = 2 * (fase % 1.0) - 1
    glote = filtro(-serra, "lowpass", 4500) + aspiracao * r.standard_normal(n)
    # Trajetórias interpoladas dos formantes e da amplitude.
    marcas = np.cumsum([0] + durs)
    centros = (marcas[:-1] + marcas[1:]) / 2

    def trilha(vals):
        return np.interp(t, centros, vals)

    F = [trilha([p[1][i] * escala_formantes for p in partes]) for i in range(3)]
    B = [trilha([p[2][i] for p in partes]) for i in range(3)]
    amp = trilha([p[3] for p in partes])
    nasal = trilha([p[4] for p in partes])
    bloco = int(0.004 * TAXA)
    saida = np.zeros(n)
    estados = [np.zeros(2) for _ in range(3)]
    for i0 in range(0, n, bloco):
        seg = glote[i0:i0 + bloco]
        y = np.zeros_like(seg)
        for k in range(3):
            fr, bw = F[k][i0], B[k][i0]
            rr = np.exp(-np.pi * bw / TAXA)
            a = [1.0, -2 * rr * np.cos(2 * np.pi * fr / TAXA), rr * rr]
            yk, estados[k] = signal.lfilter([1 - rr], a, seg, zi=estados[k])
            y += yk * (1.0, 0.7, 0.35)[k]
        saida[i0:i0 + bloco] = y
    # Nasais: abafa os agudos onde 'nasal' é alto.
    abafado = filtro(saida, "lowpass", 600)
    saida = saida * (1 - nasal) + abafado * nasal * 1.6
    saida *= amp
    saida = filtro(saida, "highpass", 90)
    return saida


def chamada_minha(r, feminina):
    """'MINHA!' gritado: m + i + nh + a (vogal 'a' longa e acentuada)."""
    j = lambda v: v * r.uniform(0.95, 1.05)
    partes = [
        (j(0.06), [280, 1200, 2500], [80, 200, 300], 0.35, 1.0),   # m
        (j(0.10), [300, 2250, 2950], [70, 120, 200], 0.85, 0.0),   # i
        (j(0.06), [280, 1900, 2700], [90, 200, 300], 0.45, 0.85),  # nh
        (j(0.20), [820, 1300, 2550], [90, 110, 180], 1.00, 0.0),   # a (tônica)
        (j(0.07), [760, 1250, 2500], [120, 160, 220], 0.25, 0.0),  # cauda do 'a'
    ]
    f0 = r.uniform(270, 310) if feminina else r.uniform(150, 175)
    x = voz(r, f0, partes, aspiracao=0.08 if feminina else 0.06,
            escala_formantes=1.15 if feminina else 1.0)
    return normalizar(bordas(x, 0.004, 0.04), 0.65)


# -------------------------------------------------------------------- interface
def nota(t, f, tau, harm=((2, 0.25), (3, 0.08))):
    s = np.sin(2 * np.pi * f * t)
    for h, a in harm:
        s += a * np.sin(2 * np.pi * f * h * t) * np.exp(-t * h * 3)
    return s * env_exp(t, tau, 0.002)


def interface_clique(r):
    t = tempo(0.05)
    x = nota(t, r.uniform(1400, 1600), 0.008, ())
    x += 0.3 * filtro(ruido(len(t), r), "highpass", 4000) * env_exp(t, 0.002, 0.0002)
    return normalizar(x, 0.4)


def interface_confirmar(r):
    t = tempo(0.22)
    x = nota(t, 880, 0.05) + 0.9 * atraso(nota(t, 1318.5, 0.07), 0.06)
    return normalizar(x, 0.45)


def ponto(r):
    # Sininho discreto: duas notas subindo (sol → dó), timbre de sino suave.
    t = tempo(0.55)
    sino = ((2.0, 0.3), (2.76, 0.12), (5.4, 0.05))
    base = 783.99 * r.uniform(0.995, 1.005)
    x = nota(t, base, 0.15, sino) + 0.9 * atraso(nota(t, base * 4 / 3, 0.18, sino), 0.09)
    return normalizar(bordas(x, 0.001, 0.05), 0.4)


def ponto_perdido(r):
    # Tom grave e curto, descendo (lá → fá), sem drama.
    t = tempo(0.55)
    x = nota(t, 220 * r.uniform(0.98, 1.02), 0.12, ((2, 0.2),)) + 0.9 * atraso(nota(t, 174.6, 0.2, ((2, 0.2),)), 0.12)
    x = filtro(x, "lowpass", 1500)
    return normalizar(bordas(x, 0.002, 0.05), 0.4)


# ------------------------------------------------------- jogadas especiais
def finta(r):
    # Finta: tapinha macio de ponta de dedos por cima do bloqueio (pouco grave, sem estalo forte).
    t = tempo(0.16)
    n = len(t)
    tap = filtro(ruido(n, r), "bandpass", [500, 2200]) * env_exp(t, 0.010, 0.0008)
    corpo = seno_varredura(t, r.uniform(300, 340), 220, 0.01) * env_exp(t, 0.035, 0.002)
    x = 0.7 * tap + 0.6 * corpo
    return normalizar(filtro(x, "lowpass", 2600), 0.42)


def ataque_forte(r):
    # Cortada forte: o 'ataque' com mais corpo grave, crack longo e um 'estouro' de ar da bola.
    x = impacto_mao(r, 0.4, r.uniform(150, 180), 4200, 0.006, 0.075, 1.1, 1.3)
    t = tempo(0.4)
    crack = filtro(ruido(len(t), r), "highpass", 2500) * env_exp(t, 0.003, 0.0002)
    sub = seno_varredura(t, 120, 55, 0.03) * env_exp(t, 0.09, 0.002)
    ar = atraso(chiado_ar(r, 0.28, 2400, 900), 0.03)
    return normalizar(x + 0.6 * crack + 0.6 * sub + 0.22 * np.pad(ar, (0, len(x) - len(ar)))[: len(x)], 1.0)


def ataque_fraco(r):
    # Cortada leve/média: tapa mais seco e curto, sem agudo estourado.
    x = impacto_mao(r, 0.22, r.uniform(190, 230), 2000, 0.005, 0.035, 0.7, 0.9)
    return normalizar(filtro(x, "lowpass", 3800), 0.55)


def bloqueio_paredao(r):
    # Bloqueio fechado (paredão): baque seco e grave + tapa duplo das mãos na bola.
    t = tempo(0.45)
    n = len(t)
    baque = seno_varredura(t, r.uniform(105, 125), 48, 0.025) * env_exp(t, 0.12, 0.002)
    soco = filtro(ruido(n, r), "lowpass", 600) * env_exp(t, 0.035, 0.0008)
    mao = impacto_mao(r, 0.45, r.uniform(170, 195), 2600, 0.004, 0.04, 0.9, 0.5)
    mao2 = atraso(impacto_mao(r, 0.45, r.uniform(160, 185), 2300, 0.004, 0.04, 0.8, 0.4), r.uniform(0.006, 0.014))
    return normalizar(1.1 * baque + 0.8 * soco + mao + 0.7 * mao2, 0.95)


def bloqueio_toque(r):
    # Bola tocou no bloqueio: 'ploc' curto e oco.
    t = tempo(0.12)
    n = len(t)
    ploc = seno_varredura(t, r.uniform(620, 700), 380, 0.015) * env_exp(t, 0.025, 0.0008)
    clique = filtro(ruido(n, r), "bandpass", [1200, 4500]) * env_exp(t, 0.003, 0.0003)
    return normalizar(ploc + 0.5 * clique, 0.5)


def bloqueio_quebrado(r):
    # Ataque que atravessa o bloqueio: impacto forte + estalo agudo + 'estilhaços' tilintando.
    t = tempo(0.55)
    n = len(t)
    base = impacto_mao(r, 0.55, r.uniform(150, 175), 3600, 0.005, 0.06, 1.0, 1.1)
    estalo = filtro(ruido(n, r), "highpass", 3500) * env_exp(t, 0.006, 0.0002)
    cacos = np.zeros(n)
    for _ in range(7):
        ti = r.uniform(0.03, 0.22)
        f = r.uniform(2800, 6500)
        tt = np.maximum(t - ti, 0)
        cacos += (t >= ti) * np.sin(2 * np.pi * f * tt) * np.exp(-tt / r.uniform(0.012, 0.03)) * r.uniform(0.15, 0.35)
    return normalizar(base + 0.7 * estalo + 0.6 * cacos, 0.98)


def levantamento(r):
    # Levantamento: ponta dos dedos, 'tic' leve e brilhante com um fiozinho de ressonância.
    t = tempo(0.14)
    n = len(t)
    tic = filtro(ruido(n, r), "bandpass", [1500, 5000]) * env_exp(t, 0.005, 0.0004)
    anel = modos(t, r, [(1900, 0.02, 0.35), (2850, 0.012, 0.2)])
    return normalizar(0.8 * tic + anel, 0.34)


def segunda(r):
    # Segunda bola (levantador manda para o outro lado): toque + 'sopro' rápido subindo.
    t = tempo(0.3)
    n = len(t)
    tap = filtro(ruido(n, r), "bandpass", [900, 3500]) * env_exp(t, 0.008, 0.0006)
    sopro = filtro(ruido(n, r), "bandpass", [1800, 6000]) * np.sin(np.pi * np.clip(t / 0.22, 0, 1)) ** 2
    x = tap + 0.35 * sopro + 0.4 * seno_varredura(t, 360, 260, 0.01) * env_exp(t, 0.03, 0.001)
    return normalizar(x, 0.5)


def recepcao_boa(r):
    # Recepção perfeita: 'pop' limpo e redondo com um brilho de sino.
    t = tempo(0.3)
    pop = seno_varredura(t, 520, r.uniform(300, 340), 0.01) * env_exp(t, 0.05, 0.001)
    sino = nota(t, r.uniform(1040, 1090), 0.09, ((2, 0.2),)) * 0.35
    clique = filtro(ruido(len(t), r), "bandpass", [1000, 3500]) * env_exp(t, 0.004, 0.0004)
    return normalizar(pop + sino + 0.4 * clique, 0.5)


def recepcao_ruim(r):
    # Recepção ruim: baque abafado + arrasto desafinado descendo.
    t = tempo(0.4)
    n = len(t)
    baque = seno_varredura(t, 150, 80, 0.02) * env_exp(t, 0.07, 0.002)
    arrasto = filtro(ruido(n, r), "bandpass", [250, 1200]) * env_exp(t, 0.06, 0.01)
    queda = seno_varredura(t, 330, 170, 0.12) * env_exp(t, 0.12, 0.01) * 0.3
    return normalizar(filtro(baque + 0.5 * arrasto + queda, "lowpass", 1800), 0.45)


def _palmas(r, dur, densidade_max, brilho, pico_em):
    """Palmas sintetizadas: estalos de ruído em instantes aleatórios, densidade em sino."""
    n = int(dur * TAXA)
    x = np.zeros(n)
    t = np.arange(n) / TAXA
    qtd = int(dur * densidade_max)
    for _ in range(qtd):
        # Instante sorteado com mais chance perto de `pico_em` (fração da duração).
        ti = float(np.clip(r.normal(pico_em, 0.22), 0.0, 0.97)) * dur
        i0 = int(ti * TAXA)
        m = min(int(0.03 * TAXA), n - i0)
        if m <= 8:
            continue
        tt = np.arange(m) / TAXA
        c = ruido(m, r) * np.exp(-tt / r.uniform(0.004, 0.009))
        x[i0:i0 + m] += c * r.uniform(0.3, 1.0)
    x = filtro(x, "bandpass", [brilho * 0.4, brilho * 1.8])
    return x, t


def torcida_ponto_nosso(r):
    # Ponto nosso: palmas crescendo + 'ahh' de multidão (ruído formantado) subindo e caindo.
    dur = 1.5
    palmas, t = _palmas(r, dur, 90, 2600, 0.38)
    mult = filtro(ruido(len(t), r), "bandpass", [350, 1400])
    mult = ressonador(mult, 700, 350) * 3
    swell = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.6
    x = 0.9 * palmas + 0.35 * mult * swell
    return normalizar(bordas(x, 0.01, 0.2), 0.55)


def torcida_ponto_deles(r):
    # Ponto deles: palmas esparsas e um 'ahhh' descendo (lamento leve), mais abafado.
    dur = 1.1
    palmas, t = _palmas(r, dur, 40, 1800, 0.3)
    mult = filtro(ruido(len(t), r), "bandpass", [250, 900])
    mult = ressonador(mult, 520 - 160 * (t / dur).mean(), 300) * 3
    swell = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.3
    x = 0.5 * filtro(palmas, "lowpass", 2200) + 0.4 * mult * swell
    return normalizar(bordas(x, 0.01, 0.2), 0.4)


def torcida_swell(r):
    # 'Oooh' curto da torcida (bloqueio/bola salva): inchaço de ruído médio.
    dur = 0.8
    t = tempo(dur)
    mult = ressonador(filtro(ruido(len(t), r), "bandpass", [300, 1600]), r.uniform(650, 800), 400) * 3
    swell = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.4
    palmas, _ = _palmas(r, dur, 30, 2400, 0.5)
    return normalizar(bordas(mult * swell + 0.4 * palmas, 0.01, 0.15), 0.4)


# ------------------------------------------------------------------ catálogo
# Eventos gravados em 22,05 kHz (conteúdo quase todo abaixo de 5 kHz).
MEIA_TAXA = {"chamada_minha_m", "chamada_minha_f", "peixinho_queda", "ponto_perdido",
             "torcida_ponto_nosso", "torcida_ponto_deles", "torcida_swell", "recepcao_ruim"}

# evento -> (função, quantidade de variações)
CATALOGO = {
    "manchete": (manchete, 6),
    "toque": (toque, 6),
    "ataque": (ataque, 6),
    "saque_flutuante": (saque_flutuante, 3),
    "saque_por_baixo": (saque_por_baixo, 3),
    "quique_concreto": (quique_concreto, 4),
    "bola_rede": (bola_rede, 3),
    "antena": (antena, 3),
    "bloqueio": (bloqueio, 3),
    "passos": (passos, 4),
    "peixinho_queda": (peixinho_queda, 3),
    "apito_curto": (lambda r: apito(r, r.uniform(0.32, 0.4)), 2),
    "apito_longo": (lambda r: apito(r, r.uniform(0.8, 0.9)), 2),
    "chamada_minha_m": (lambda r: chamada_minha(r, False), 2),
    "chamada_minha_f": (lambda r: chamada_minha(r, True), 2),
    "interface_clique": (interface_clique, 1),
    "interface_confirmar": (interface_confirmar, 1),
    "ponto": (ponto, 2),
    "ponto_perdido": (ponto_perdido, 2),
    "ambiente": (ambiente, 1),
    # Jogadas especiais (camadas extras por cima do som base do contato).
    "finta": (finta, 3),
    "ataque_forte": (ataque_forte, 5),
    "ataque_fraco": (ataque_fraco, 3),
    "bloqueio_paredao": (bloqueio_paredao, 3),
    "bloqueio_toque": (bloqueio_toque, 3),
    "bloqueio_quebrado": (bloqueio_quebrado, 2),
    "levantamento": (levantamento, 3),
    "segunda": (segunda, 2),
    "recepcao_boa": (recepcao_boa, 2),
    "recepcao_ruim": (recepcao_ruim, 2),
    "torcida_ponto_nosso": (torcida_ponto_nosso, 2),
    "torcida_ponto_deles": (torcida_ponto_deles, 2),
    "torcida_swell": (torcida_swell, 2),
}


## Contatos e quiques com o "lugar" da quadra (eco curto dos prédios): evento -> molhado.
COM_ESPACO = {
    "manchete": 0.22, "toque": 0.18, "ataque": 0.3, "saque_flutuante": 0.28, "saque_por_baixo": 0.22,
    "bloqueio": 0.28, "quique_concreto": 0.3, "ataque_forte": 0.38, "ataque_fraco": 0.25,
    "bloqueio_paredao": 0.35, "bloqueio_toque": 0.25, "bloqueio_quebrado": 0.32, "peixinho_queda": 0.2,
    "apito_curto": 0.3, "apito_longo": 0.3,
}


def gravar_wav(caminho, x, taxa, laco=False):
    """Grava WAV PCM 16 bits mono. Com laco=True inclui o bloco 'smpl' (laço do arquivo todo),
    que o importador do Godot ('Detect From WAV') reconhece."""
    pcm = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2").tobytes()
    with wave.open(caminho, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(taxa)
        w.writeframes(pcm)
    if laco:
        n = len(x)
        smpl = struct.pack("<9I", 0, 0, int(1e9 / taxa), 60, 0, 0, 0, 1, 0)
        smpl += struct.pack("<6I", 0, 0, 0, n - 1, 0, 0)
        with open(caminho, "r+b") as f:
            dados = f.read()
            dados += b"smpl" + struct.pack("<I", len(smpl)) + smpl
            dados = dados[:4] + struct.pack("<I", len(dados) - 8) + dados[8:]
            f.seek(0)
            f.write(dados)


def analisar(nome, x, taxa):
    pico = np.max(np.abs(x))
    rms = np.sqrt(np.mean(x ** 2))
    esp = np.abs(np.fft.rfft(x))
    fr = np.fft.rfftfreq(len(x), 1 / taxa)
    centro = np.sum(fr * esp) / np.sum(esp)
    dom = fr[np.argmax(esp)]
    # Duração útil: até o envelope cair 40 dB abaixo do pico.
    acima = np.nonzero(np.abs(x) > pico * 0.01)[0]
    util = (acima[-1] + 1) / taxa if len(acima) else 0
    print(f"{nome:26s} dur {len(x)/taxa:5.2f}s util {util:5.2f}s pico {20*np.log10(pico):6.1f}dB "
          f"rms {20*np.log10(rms):6.1f}dB centroide {centro:6.0f}Hz dominante {dom:6.0f}Hz")


def main():
    os.makedirs(PASTA, exist_ok=True)
    total = 0
    mostrar = "--analise" in sys.argv
    for evento, (func, qtd) in CATALOGO.items():
        for i in range(1, qtd + 1):
            nome = f"{evento}_{i}"
            r = rng_para(nome)
            res = func(r)
            x, taxa = res if isinstance(res, tuple) else (res, TAXA)
            if evento in COM_ESPACO:
                pico = np.max(np.abs(x))
                x = normalizar(espaco(x, r, COM_ESPACO[evento]), pico)
            if evento != "ambiente":
                x = aparar(bordas(x))
            if evento in MEIA_TAXA:
                x, taxa = signal.resample_poly(x, 1, 2), TAXA // 2
            caminho = os.path.join(PASTA, nome + ".wav")
            gravar_wav(caminho, x, taxa, laco=(evento == "ambiente"))
            total += os.path.getsize(caminho)
            if mostrar:
                analisar(nome, x, taxa)
    print(f"Total: {total/1024:.0f} KB em {PASTA}")


if __name__ == "__main__":
    main()
