## Testes do placar (ponto por rally, sets, tie-break, saque) e das estatísticas.
extends CasoTeste

const REGRAS_4X4 := preload("res://data/regras_4x4.tres")
const REGRAS_OFICIAIS := preload("res://data/regras_oficiais.tres")
const A := Arbitro.LADO_A
const B := Arbitro.LADO_B


func _marcar(p: Placar, lado: int, n: int) -> void:
	for i in n:
		p.registrar_ponto(lado)


func test_set_de_15_com_vantagem_de_2() -> void:
	var p := Placar.new(REGRAS_4X4)
	var fim: Array = []
	p.partida_terminada.connect(func(l: int) -> void: fim.append(l))
	for i in 14:
		p.registrar_ponto(A)
		p.registrar_ponto(B)
	verificar_igual(Vector2i(p.pontos_a, p.pontos_b), Vector2i(14, 14), "14 x 14")
	p.registrar_ponto(A)
	verificar(not p.terminada, "15 x 14 não fecha")
	p.registrar_ponto(B)
	p.registrar_ponto(A)
	verificar(not p.terminada, "16 x 15 não fecha")
	p.registrar_ponto(A)
	verificar(p.terminada, "17 x 15 fecha")
	verificar_igual(fim, [A], "partida terminada para A")
	verificar_igual(p.historico_sets, [Vector2i(17, 15)] as Array[Vector2i], "placar do set guardado")
	p.registrar_ponto(B)
	verificar_igual(p.pontos_b, 15, "depois do fim não marca mais")


func test_16_a_14() -> void:
	var p := Placar.new(REGRAS_4X4)
	for i in 14:
		p.registrar_ponto(A)
		p.registrar_ponto(B)
	_marcar(p, A, 2)
	verificar(p.terminada and p.vencedor == A, "16 x 14 fecha")


func test_saque_vai_para_quem_venceu_o_rally() -> void:
	var p := Placar.new(REGRAS_4X4, B)
	verificar_igual(p.sacador, B, "primeiro sacador")
	p.registrar_ponto(A)
	verificar_igual(p.sacador, A, "A venceu, A saca")
	p.registrar_ponto(A)
	verificar_igual(p.sacador, A, "continua sacando")
	p.registrar_ponto(B)
	verificar_igual(p.sacador, B, "B recuperou o saque")


func test_melhor_de_3_com_tie_break() -> void:
	var p := Placar.new(REGRAS_OFICIAIS, A)
	var sets: Array = []
	p.set_terminado.connect(func(l: int, s: Vector2i) -> void: sets.append([l, s]))
	_marcar(p, A, 25)
	verificar_igual(Vector2i(p.sets_a, p.sets_b), Vector2i(1, 0), "A ganhou o 1º set")
	verificar_igual(p.pontos_a + p.pontos_b, 0, "pontos zeram")
	verificar_igual(p.sacador, B, "1º saque do set alterna")
	verificar(not p.e_tie_break(), "2º set não é tie-break")
	_marcar(p, B, 25)
	verificar(p.e_tie_break(), "3º set é tie-break")
	verificar_igual(p.pontos_para_fechar(), 15, "tie-break de 15")
	verificar(p.texto_placar().contains("tie-break"), "texto mostra tie-break")
	_marcar(p, B, 14)
	_marcar(p, A, 14)
	_marcar(p, B, 2)
	verificar(p.terminada, "16 x 14 no tie-break fecha")
	verificar_igual(p.vencedor, B, "B venceu")
	verificar_igual(sets.size(), 3, "3 sets")
	verificar_igual(sets[2], [B, Vector2i(1, 2)], "sinal do último set")


func test_texto_placar() -> void:
	var p := Placar.new(REGRAS_OFICIAIS)
	_marcar(p, A, 3)
	p.registrar_ponto(B)
	verificar_igual(p.texto_placar(), "seu time 3 x 1 adversário · sets 0 x 0 · 1º set", "texto")
	var q := Placar.new(REGRAS_4X4)
	_marcar(q, A, 15)
	verificar(q.texto_placar().contains("vitória do seu time"), "texto de fim: " + q.texto_placar())


func test_arbitro_e_placar_juntos() -> void:
	var quadra: ConfigQuadra = load("res://data/quadra_oficial.tres")
	var arb := Arbitro.new(REGRAS_4X4, quadra)
	var p := Placar.new(REGRAS_4X4, A)
	arb.ponto.connect(func(l: int, _m: int, _d: String) -> void: p.registrar_ponto(l))
	arb.iniciar_rally(p.sacador)
	arb.registrar_toque(1, A, Arbitro.Tipo.SAQUE, 0.0)
	arb.registrar_toque(2, A, Arbitro.Tipo.TOQUE, 0.3)
	verificar_igual(Vector2i(p.pontos_a, p.pontos_b), Vector2i(0, 1), "falta de A = ponto de B")
	verificar_igual(p.sacador, B, "B saca")


func test_estatisticas() -> void:
	var e := Estatisticas.new()
	e.registrar_toque(7, Arbitro.Tipo.ATAQUE)
	e.registrar_toque(7, Arbitro.Tipo.ATAQUE)
	e.registrar_toque(7, Arbitro.Tipo.MANCHETE)
	e.registrar_ponto_ataque(7)
	e.registrar_ace(7)
	e.registrar_erro(3)
	e.registrar_ponto_bloqueio(3)
	e.registrar_recepcao(3, "A")
	e.registrar_recepcao(3, "C")
	e.registrar_recepcao(3, "X")
	var r := e.resumo()
	verificar_igual(r[7]["toques"][Arbitro.Tipo.ATAQUE], 2, "2 ataques")
	verificar_igual(r[7]["pontos_ataque"], 1, "ponto de ataque")
	verificar_igual(r[7]["aces"], 1, "ace")
	verificar_igual(r[3]["erros"], 1, "erro")
	verificar_igual(r[3]["pontos_bloqueio"], 1, "bloqueio")
	verificar_igual(r[3]["recepcoes"], {"A": 1, "B": 0, "C": 1}, "recepções A/B/C")
