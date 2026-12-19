#!/usr/bin/env python3
"""Corta as frases dos jogadores geradas na ElevenLabs (um áudio por voz com todas as frases)
em arquivos separados: assets/vozes/<frase>_<voz>.ogg (mono, 22 kHz, volume normalizado).

Os tempos (início da 1ª palavra, fim da última, em s) vieram do alinhamento de palavras
que a ElevenLabs devolve junto com o áudio. Uso: python3 tools/cortar_vozes.py <pasta_com_mp3>
"""
import os
import subprocess
import sys

FRASES = ["minha", "deixa", "bola", "de_graca", "finta", "bloqueio_duplo", "pega", "desgracado",
          "vai", "explora", "fora", "boa", "cobre", "aqui", "segura", "vamo", "que_isso", "ta_dentro"]
TEMPOS = {
    "m1": [(0.133, 0.56), (1.271, 1.76), (2.391, 2.8), (3.504, 4.4), (4.72, 5.48), (5.976, 6.88),
           (7.2, 7.88), (8.24, 9.4), (9.68, 10.28), (10.848, 11.6), (11.92, 12.6), (12.88, 13.64),
           (13.92, 14.6), (14.88, 15.48), (15.76, 16.48), (16.72, 17.4), (17.68, 18.56), (18.8, 19.68)],
    "m2": [(0.133, 0.56), (1.328, 1.76), (2.384, 2.8), (3.351, 4.32), (4.64, 5.36), (5.68, 6.84),
           (7.12, 7.8), (8.218, 9.24), (9.52, 10.12), (10.4, 11.4), (11.76, 12.4), (12.64, 13.44),
           (13.68, 14.32), (14.56, 15.2), (15.44, 16.16), (16.4, 17.08), (17.498, 18.32), (18.56, 19.44)],
    "f1": [(0.14, 0.72), (1.417, 2.0), (2.789, 3.36), (4.0, 4.92), (5.59, 6.2), (6.8, 7.88),
           (8.467, 9.1), (9.6, 10.74), (11.36, 11.867), (12.4, 13.307), (13.92, 14.507), (15.12, 15.8),
           (16.373, 16.92), (17.52, 18.04), (18.64, 19.4), (19.92, 20.6), (21.04, 21.94), (22.387, 23.36)],
}
ARQUIVO = {"m1": "luan.mp3", "m2": "cristian.mp3", "f1": "alice.mp3"}
ANTES, DEPOIS = 0.04, 0.12
SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "vozes")


def main():
    origem = sys.argv[1]
    os.makedirs(SAIDA, exist_ok=True)
    for voz, tempos in TEMPOS.items():
        for frase, (ini, fim) in zip(FRASES, tempos):
            a = max(ini - ANTES, 0.0)
            dur = fim + DEPOIS - a
            destino = os.path.join(SAIDA, f"{frase}_{voz}.ogg")
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-ss", f"{a:.3f}", "-t", f"{dur:.3f}",
                            "-i", os.path.join(origem, ARQUIVO[voz]), "-ac", "1", "-ar", "22050",
                            "-af", f"afade=t=out:st={dur - 0.05:.3f}:d=0.05,loudnorm=I=-14:TP=-1.5",
                            "-c:a", "libvorbis", "-q:a", "3", destino], check=True)
    print("ok:", len(os.listdir(SAIDA)), "arquivos")


if __name__ == "__main__":
    main()
