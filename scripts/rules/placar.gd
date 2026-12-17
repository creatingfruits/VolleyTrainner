## Placar no sistema de ponto por rally: quem vence o rally marca e saca o próximo.
## Sets com vantagem mínima, tie-break no set decisivo e fim de partida.
## O primeiro saque de cada set alterna entre os times.
class_name Placar
extends RefCounted

signal set_terminado(lado_vencedor: int, placar_sets: Vector2i)
signal partida_terminada(lado_vencedor: int)

var cfg: ConfigRegras
var pontos_a := 0
var pontos_b := 0
var sets_a := 0
var sets_b := 0
## Quem saca o próximo rally.
var sacador := Arbitro.LADO_A
## Número do set em andamento (começa em 1).
var set_atual := 1
var terminada := false
var vencedor := Arbitro.NENHUM
## Placar final de cada set já jogado (x = time A, y = time B).
var historico_sets: Array[Vector2i] = []

var _primeiro_sacador_set := Arbitro.LADO_A


func _init(config_regras: ConfigRegras, primeiro_sacador := Arbitro.LADO_A) -> void:
	cfg = config_regras
	sacador = primeiro_sacador
	_primeiro_sacador_set = primeiro_sacador


func pontos_de(lado: int) -> int:
	return pontos_a if lado == Arbitro.LADO_A else pontos_b


func sets_de(lado: int) -> int:
	return sets_a if lado == Arbitro.LADO_A else sets_b


## Set decisivo (com mais de um set para vencer e os dois a um set da vitória).
func e_tie_break() -> bool:
	var ultimo := cfg.sets_para_vencer - 1
	return cfg.sets_para_vencer > 1 and sets_a == ultimo and sets_b == ultimo


func pontos_para_fechar() -> int:
	return cfg.pontos_tie_break if e_tie_break() else cfg.pontos_por_set


func registrar_ponto(lado: int) -> void:
	if terminada:
		return
	if lado == Arbitro.LADO_A:
		pontos_a += 1
	else:
		pontos_b += 1
	sacador = lado
	if _set_fechou():
		_fechar_set(lado)


func _set_fechou() -> bool:
	return maxi(pontos_a, pontos_b) >= pontos_para_fechar() \
		and absi(pontos_a - pontos_b) >= cfg.diferenca_minima


func _fechar_set(lado: int) -> void:
	historico_sets.append(Vector2i(pontos_a, pontos_b))
	if lado == Arbitro.LADO_A:
		sets_a += 1
	else:
		sets_b += 1
	set_terminado.emit(lado, Vector2i(sets_a, sets_b))
	if sets_de(lado) >= cfg.sets_para_vencer:
		terminada = true
		vencedor = lado
		partida_terminada.emit(lado)
		return
	pontos_a = 0
	pontos_b = 0
	set_atual += 1
	_primeiro_sacador_set = -_primeiro_sacador_set
	sacador = _primeiro_sacador_set


## Ex.: "seu time 12 x 10 adversário · sets 1 x 0 · 2º set (tie-break)".
func texto_placar() -> String:
	var texto := "%s %d x %d %s" % [cfg.nome_time_a, pontos_a, pontos_b, cfg.nome_time_b]
	if cfg.sets_para_vencer > 1:
		texto += " · sets %d x %d" % [sets_a, sets_b]
	if terminada:
		return texto + " · fim de jogo, vitória do %s" % _nome(vencedor)
	texto += " · %dº set" % set_atual
	if e_tie_break():
		texto += " (tie-break)"
	return texto


func _nome(lado: int) -> String:
	return cfg.nome_time_a if lado == Arbitro.LADO_A else cfg.nome_time_b
