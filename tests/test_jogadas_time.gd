## Testes das jogadas combinadas (bola de meia, de tempo, isca correndo no meio) e da
## distribuição do levantador quando o jogador humano é um dos atacantes.
extends CasoTeste

const RALLIES := 40
var form: Formacao4x4 = load("res://data/formacao_4x4.tres")
var _cache := {}


func _cfg(nivel: String) -> ConfigBot:
	return (load("res://data/bot_%s.tres" % nivel) as ConfigBot).duplicate()


## Rallies só de bots; soma os contadores dos cérebros e o máximo de toques seguidos.
func _rodar(chave: String, cfg: ConfigBot) -> Dictionary:
	if _cache.has(chave):
		return _cache[chave]
	var r := {"contadores": {}, "max_toques": 0}
	var ordem := [2, 3, 1, 0, 6, 7, 5, 4]
	for s in RALLIES:
		var sim := SimuladorRally.new(cfg, cfg, form, s + 501)
		sim.variar_atletas()
		sim.comecar_saque(ordem[s % ordem.size()])
		for _i in 360:
			sim.passo()
		sim.autorizar_saque()
		sim.rodar(15.0)
		r["max_toques"] = maxi(r["max_toques"], sim.max_toques_seguidos)
		for c in sim.cerebros:
			if c == null:
				continue
			for k in c.contadores:
				r["contadores"][k] = int(r["contadores"].get(k, 0)) + int(c.contadores[k])
		sim.liberar()
	_cache[chave] = r
	return r


func _n(r: Dictionary, k: String) -> int:
	return int(r["contadores"].get(k, 0))


func test_bola_de_tempo_e_de_meia_acontecem_e_sao_atacadas() -> void:
	var c := _cfg("avancado")
	c.peso_jogada_ponta = 0.2
	c.peso_jogada_meia = 1.0
	c.peso_jogada_tempo = 1.0
	var r := _rodar("jogadas", c)
	var tempo := _n(r, "jogada_tempo")
	var meia := _n(r, "jogada_meia")
	verificar(tempo >= 3, "bola de tempo acontece (%d)" % tempo)
	verificar(meia >= 3, "bola de meia acontece (%d)" % meia)
	var atacadas := _n(r, "~tempo_atacada") + _n(r, "~meia_atacada")
	var total := atacadas + _n(r, "~tempo_perdida") + _n(r, "~meia_perdida")
	verificar(atacadas >= int(ceil(0.6 * total)), "jogadas combinadas viram ataque (%d/%d)" % [atacadas, total])
	verificar(r["max_toques"] <= 3, "jogadas não quebram a regra de 3 toques")


func test_isca_corre_a_bola_de_tempo() -> void:
	var c := _cfg("avancado")
	c.chance_combinacao = 1.0
	c.chance_isca_no_tempo = 1.0
	c.distancia_max_isca = 9.0
	var r := _rodar("isca_tempo", c)
	verificar(_n(r, "isca_no_tempo") >= 3, "a isca corre a bola de tempo no meio (%d)" % _n(r, "isca_no_tempo"))
	verificar(_n(r, "isca") >= 2, "a isca salta (%d)" % _n(r, "isca"))
	verificar(r["max_toques"] <= 3, "isca não vira toque extra")


func test_iniciante_nao_faz_jogada_de_tempo() -> void:
	var r := _rodar("iniciante", _cfg("iniciante"))
	verificar(_n(r, "jogada_tempo") == 0, "iniciante só joga na ponta (%d bolas de tempo)" % _n(r, "jogada_tempo"))


## Humano na ponta esquerda (corre como um bot, "proxy"): quantos levantamentos do levantador
## do time vão para ele, sem e com o pedido de bola.
func _levantamentos_para_humano(pedindo: bool) -> Vector2i:
	var cfg := _cfg("intermediario")
	var proxy := cfg.duplicate() as ConfigBot
	var humano := 1  # id 1 = ponta esquerda do lado 1
	var para_ele := 0
	var total := 0
	var ordem := [2, 3, 0, 6, 7, 5, 4]
	for s in RALLIES:
		var sim := SimuladorRally.new(cfg, cfg, form, s + 701, humano, proxy)
		sim.variar_atletas()
		sim.comecar_saque(ordem[s % ordem.size()])
		for _i in 360:
			sim.passo()
		sim.autorizar_saque()
		var n := 0
		var h := sim.atletas[humano]
		for _k in int(15.0 / SimuladorRally.DT):
			if pedindo and sim.contexto.toques_lado == 1 and sim.contexto.ultimo_toque != null \
					and sim.contexto.ultimo_toque.lado == h.lado and sim.contexto.pedido_bola != h:
				sim.contexto.pedir_bola(h)
			sim.passo()
			if sim.toques.size() > n:
				n = sim.toques.size()
				var t: SimuladorRally.Toque = sim.toques[n - 1]
				var c: CerebroBot = sim.cerebros[t.atleta.id_jogador]
				if t.atleta.lado == h.lado and t.toque_do_lado == 2 and c != null and c.papel_levantado() >= 0:
					total += 1
					if c.papel_levantado() == ContextoJogo.Papel.PONTA_ESQUERDA:
						para_ele += 1
				if sim.contexto.toques_lado >= 2 or t.atleta.lado != h.lado:
					sim.contexto.pedido_bola = null  # como no Modo4x4: o pedido vale até o levantamento
			if sim.fim:
				break
		sim.liberar()
	return Vector2i(para_ele, total)


func test_levantador_distribui_para_o_humano() -> void:
	var r := _levantamentos_para_humano(false)
	verificar(r.y >= 8, "houve levantamentos do time do humano (%d)" % r.y)
	verificar(r.x >= int(ceil(0.35 * r.y)), "humano recebe ≥ 35%% dos levantamentos sem pedir (%d/%d)" % [r.x, r.y])


func test_pedido_de_bola_e_atendido() -> void:
	var r := _levantamentos_para_humano(true)
	verificar(r.y >= 8, "houve levantamentos do time do humano (%d)" % r.y)
	verificar(r.x >= int(ceil(0.7 * r.y)), "quem pede a bola recebe ≥ 70%% (%d/%d)" % [r.x, r.y])


func test_distribuicao_alterna_atacantes() -> void:
	var c := ContextoJogo.new()
	for _i in 4:
		c.registrar_distribuicao(1, ContextoJogo.Papel.PONTA_ESQUERDA, 0.8)
	verificar(c.levantamentos_recentes(1, ContextoJogo.Papel.PONTA_ESQUERDA) > 2.5, "memória soma os levantamentos recentes")
	verificar(is_zero_approx(c.levantamentos_recentes(1, ContextoJogo.Papel.PONTA_DIREITA)), "quem não recebeu fica com zero")
	verificar(is_zero_approx(c.levantamentos_recentes(-1, ContextoJogo.Papel.PONTA_ESQUERDA)), "cada time tem a sua memória")


func test_bola_chutada_na_ponta_acontece_e_e_atacada() -> void:
	var c := _cfg("avancado")
	c.peso_jogada_ponta = 0.2
	c.peso_jogada_meia = 0.0
	c.peso_jogada_tempo = 0.0
	c.peso_jogada_chutada = 1.0
	var r := _rodar("chutada", c)
	var n := _n(r, "jogada_chutada")
	verificar(n >= 3, "bola chutada acontece (%d)" % n)
	var atacadas := _n(r, "~chutada_atacada")
	var total := atacadas + _n(r, "~chutada_perdida")
	verificar(atacadas >= int(ceil(0.6 * total)), "bola chutada vira ataque (%d/%d)" % [atacadas, total])
