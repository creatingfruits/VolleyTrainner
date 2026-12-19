# Vozes dos jogadores

Frases gritadas pelos atletas, geradas com a **ElevenLabs** (conta do dono do projeto, modelo eleven_v4)
em três vozes brasileiras da biblioteca: `m1` = Luan, `m2` = Cristian Ronald, `f1` = Alice.
Um áudio por voz com todas as frases; `tools/cortar_vozes.py` corta cada frase pelo alinhamento de
palavras que a ElevenLabs devolve e grava `<frase>_<voz>.ogg` (mono, 22 kHz, volume normalizado).

Frases: minha, deixa, bola, de_graca, finta, bloqueio_duplo, pega, desgracado, vai, explora (a mão),
fora, boa, cobre, aqui, segura, vamo, que_isso, ta_dentro.

Quem fala o quê e quando: `scripts/audio/vozes_jogadas.gd` (VozesJogadas). Volume = "Vozes dos
jogadores" nas configurações.
