## Escolhas feitas no menu e levadas para a partida (sem autoload).
class_name Sessao
extends RefCounted

## Papel do jogador no 4x4 (ContextoJogo.Papel).
static var papel_jogador := 1  # PONTA_ESQUERDA
## 0 iniciante, 1 intermediário, 2 avançado
static var dificuldade := 1
static var regras_caminho := "res://data/regras_4x4.tres"
## Autojogo: o atleta do jogador também é controlado por um bot (testes e demonstração).
static var autojogo := false
