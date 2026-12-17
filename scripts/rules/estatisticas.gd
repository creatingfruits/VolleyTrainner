## Contadores de estatísticas por jogador (o jogo informa os lances; aqui só soma).
## Base para o resumo do fim de partida (etapa 3).
class_name Estatisticas
extends RefCounted

const QUALIDADES_RECEPCAO := ["A", "B", "C"]

var _jogadores := {}


func registrar_toque(id_jogador: int, tipo: int) -> void:
	var toques: Dictionary = _de(id_jogador)["toques"]
	toques[tipo] = toques.get(tipo, 0) + 1


func registrar_ponto_ataque(id_jogador: int) -> void:
	_somar(id_jogador, "pontos_ataque")


func registrar_erro(id_jogador: int) -> void:
	_somar(id_jogador, "erros")


func registrar_ace(id_jogador: int) -> void:
	_somar(id_jogador, "aces")


func registrar_ponto_bloqueio(id_jogador: int) -> void:
	_somar(id_jogador, "pontos_bloqueio")


## Qualidade do passe: "A" (perfeito), "B" (jogável) ou "C" (ruim).
func registrar_recepcao(id_jogador: int, qualidade: String) -> void:
	if qualidade in QUALIDADES_RECEPCAO:
		var rec: Dictionary = _de(id_jogador)["recepcoes"]
		rec[qualidade] += 1


func resumo_jogador(id_jogador: int) -> Dictionary:
	return _de(id_jogador).duplicate(true)


## {id_jogador: {toques: {tipo: n}, pontos_ataque, erros, aces, pontos_bloqueio, recepcoes: {A, B, C}}}
func resumo() -> Dictionary:
	return _jogadores.duplicate(true)


func _somar(id_jogador: int, chave: String) -> void:
	_de(id_jogador)[chave] += 1


func _de(id_jogador: int) -> Dictionary:
	if not _jogadores.has(id_jogador):
		_jogadores[id_jogador] = {
			"toques": {}, "pontos_ataque": 0, "erros": 0, "aces": 0, "pontos_bloqueio": 0,
			"recepcoes": {"A": 0, "B": 0, "C": 0},
		}
	return _jogadores[id_jogador]
