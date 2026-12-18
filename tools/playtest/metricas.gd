## Contadores e listas do playtest, separados por "grupo" (cenário/papel/opção).
## Também segue o que acontece DEPOIS de cada toque do jogador (o levantamento foi atacado?
## o ataque virou ponto?) e guarda os primeiros contextos de cada estado preso.
extends RefCounted

var grupo := "?"
var contadores := {}  # grupo -> {chave: int}
var listas := {}  # grupo -> {chave: Array[float]}
var tempos := {}  # grupo -> {chave: float}
var bugs := {}  # chave -> {n, exemplos: []}
var _ultima_falta := {}
var _pendentes: Array[Dictionary] = []


func inc(chave: String, n := 1) -> void:
	var g: Dictionary = contadores.get_or_add(grupo, {})
	g[chave] = g.get(chave, 0) + n


func add(chave: String, v: float) -> void:
	var g: Dictionary = listas.get_or_add(grupo, {})
	g.get_or_add(chave, []).append(v)


func add_tempo(chave: String, dt: float) -> void:
	var g: Dictionary = tempos.get_or_add(grupo, {})
	g[chave] = g.get(chave, 0.0) + dt


func bug(chave: String, h) -> void:
	var b: Dictionary = bugs.get_or_add(chave, {"n": 0, "exemplos": []})
	b["n"] += 1
	if b["exemplos"].size() < 3:
		var j: AtletaJogador = h.jog
		b["exemplos"].append("%s fase=%s estado=%s acao=%s armada=%s plano=%s t=%.2f z=%.2f ts=%.2f" % [grupo,
			ContextoJogo.Fase.keys()[h.modo.contexto.fase], Atleta.Estado.keys()[j.estado],
			Atleta.Acao.keys()[j.acao], Atleta.Acao.keys()[h.modo.acao_armada_jogador],
			h.Plano.keys()[h.plano], h.modo.tempo, j.posicao_fisica().z, Engine.time_scale])
	inc("BUG_" + chave)


# ------------------------------------------------------------------ Toques do jogador

func registrar_contato_jogador(h, acao: Atleta.Acao, q: float) -> void:
	var modo: Modo4x4 = h.modo
	var c := modo.contexto
	var falta := _falta_neste_contato(modo)
	var nome: String = Atleta.Acao.keys()[acao]
	inc("toque_" + nome)
	add("q_" + nome, q)
	if falta != "":
		inc("falta_no_toque_%s_%s" % [nome, falta])
	var leitura := LeituraBola.new()
	leitura.ler(modo.bola.fisica, modo.tempo, 5.0)
	var queda := c.previsao_ponto
	var lado: int = h.jog.lado
	match acao:
		Atleta.Acao.MANCHETE, Atleta.Acao.PEIXINHO:
			if c.toques_lado == 1:
				var z := modo.zona_levantador(lado)
				var d := Vector2(queda.x - z.x, queda.z - z.z).length()
				add("recep_dist_zona", d)
				inc("recep_total")
				inc("recep_" + ("A" if d < 1.5 else ("B" if d < 3.0 else "C")))
				if ContextoJogo.lado_do_ponto(queda) != lado:
					inc("recep_passou_rede")
				_pendentes.append({"tipo": "recepcao", "t": modo.tempo})
		Atleta.Acao.TOQUE:
			if c.toques_lado == 2 and c.papel(h.jog) == ContextoJogo.Papel.LEVANTADOR:
				var op: int = h.opcao_lev
				inc("lev_total")
				if falta != "":
					inc("lev_falta_" + falta)
				var ap := leitura.pos[leitura.indice_apice(0)].y
				if op == Modo4x4.LEV_PASSAR:
					var r: Dictionary = modo.bola.fisica.prever_queda()
					inc("seg_bola_passou" if r["cruzou_dentro"] else "seg_bola_nao_passou")
					if r["cruzou_dentro"] and modo.quadra.ponto_dentro(r["ponto"]):
						inc("seg_bola_dentro")
					add("seg_bola_apice", ap)
				else:
					var alvo: Vector3 = modo.opcoes_levantamento()[op]
					add("lev_erro_alvo_m", Vector2(queda.x - alvo.x, queda.z - alvo.z).length())
					var apices: Array[float] = h.jog.controles.apices_levantamento
					var esperado := maxf(apices[h.altura_lev], modo.bola.fisica.posicao.y + h.jog.controles.folga_apice)
					add("lev_apice", ap)
					add("lev_erro_apice", ap - esperado)
					add("lev_q", q)
				if falta == "":
					_pendentes.append({"tipo": "lev", "op": op, "t": modo.tempo})
		Atleta.Acao.ATAQUE:
			var r: Dictionary = modo.bola.fisica.prever_queda()
			inc("ataque_total")
			add("ataque_q", q)
			if r["tocou_rede"]:
				inc("ataque_tocou_rede")
			if r["cruzou_dentro"]:
				inc("ataque_passou")
				if modo.quadra.ponto_dentro(r["ponto"]) and ContextoJogo.lado_do_ponto(r["ponto"]) != lado:
					inc("ataque_dentro")
			add("ataque_vel_kmh", modo.bola.fisica.velocidade.length() * 3.6)
			_pendentes.append({"tipo": "ataque", "t": modo.tempo})
		Atleta.Acao.BLOQUEIO:
			inc("bloqueio_toques")
			_pendentes.append({"tipo": "bloqueio", "t": modo.tempo})


func registrar_contato_outro(h, a: Atleta, acao: Atleta.Acao, _q: float) -> void:
	var lado: int = h.jog.lado
	_registrar_levantamento_bot(h, a, acao)
	var novos: Array[Dictionary] = []
	for p in _pendentes:
		match p["tipo"]:
			"lev":
				if a.lado == lado and a != h.jog:
					var g: String = "lev_atacado" if acao == Atleta.Acao.ATAQUE else ("lev_largada_bot" if acao == Atleta.Acao.TOQUE else "lev_bot_salvou_" + Atleta.Acao.keys()[acao])
					inc(g)
					inc("lev_op%d_%s" % [p["op"], "atacado" if acao == Atleta.Acao.ATAQUE else "nao_atacado"])
				else:
					inc("lev_outro_lado_tocou")
					inc("lev_op%d_nao_atacado" % p["op"])
			"recepcao":
				if a.lado == lado:
					var papel: int = h.modo.contexto.papel(a)
					inc("recep_2o_toque_" + ("levantador" if papel == ContextoJogo.Papel.LEVANTADOR else "outro"))
			"ataque":
				if a.lado != lado:
					inc("ataque_bloqueado" if acao == Atleta.Acao.BLOQUEIO else "ataque_defendido")
			"bloqueio":
				pass
	_pendentes = novos


## Levantamento de um bot do time do jogador (2º toque): foi para o jogador ou para outro?
func _registrar_levantamento_bot(h, a: Atleta, acao: Atleta.Acao) -> void:
	var modo: Modo4x4 = h.modo
	var c := modo.contexto
	if a.lado != h.jog.lado or a == h.jog or c.toques_lado != 2 or not modo.cerebros.has(a):
		return
	if acao != Atleta.Acao.TOQUE and acao != Atleta.Acao.MANCHETE:
		return
	var papel: int = modo.cerebros[a].papel_levantado()
	if papel < 0:
		return
	inc("set_bot_total")
	inc("set_para_jogador" if papel == c.papel(h.jog) else "set_para_outro")


func registrar_ponto(h, vencedor: int, motivo: int) -> void:
	var modo: Modo4x4 = h.modo
	var lado: int = h.jog.lado
	var nome: String = Arbitro.Motivo.keys()[motivo]
	_ultima_falta = {"t": modo.tempo, "motivo": nome}
	inc("pontos")
	inc("pontos_ganhos" if vencedor == lado else "pontos_perdidos")
	if vencedor != lado:
		inc("perdido_" + nome)
		# Rede/invasão do nosso lado: só o humano pode cometer (bots param antes da rede).
		if motivo == Arbitro.Motivo.TOQUE_NA_REDE or motivo == Arbitro.Motivo.INVASAO:
			var z: float = absf(h.jog.posicao_fisica().z)
			inc("jogador_" + nome if z < 0.6 else "bot_" + nome)
	for p in _pendentes:
		match p["tipo"]:
			"lev":
				# Sem contato de companheiro depois do levantamento: a bola morreu.
				inc("lev_morreu_" + nome)
				inc("lev_op%d_nao_atacado" % p["op"])
			"ataque":
				inc("ataque_ponto" if vencedor == lado else "ataque_perdeu_" + nome)
			"bloqueio":
				inc("bloqueio_ponto" if vencedor == lado else "bloqueio_perdeu_" + nome)
			"recepcao":
				inc("recep_rally_ganho" if vencedor == lado else "recep_rally_perdido")
	_pendentes.clear()


## A falta (condução/dois toques) é marcada DENTRO do contato, antes do sinal contato_feito.
func _falta_neste_contato(modo: Modo4x4) -> String:
	if _ultima_falta.is_empty() or not is_equal_approx(_ultima_falta["t"], modo.tempo):
		return ""
	return _ultima_falta["motivo"]


func registrar_tentativa(_h, t: Dictionary) -> void:
	match t.get("tipo", ""):
		"ataque":
			inc("tent_ataque")
			inc("tent_ataque_" + str(t.get("resultado", "?")))
			if t.get("virou_bloqueio", false):
				inc("tent_ataque_VIROU_BLOQUEIO")
			if t.has("passada"):
				inc("tent_ataque_passada_" + str(t["passada"]))
				add("tent_ataque_vel_decolagem", t["vel_decolagem"])
				add("tent_ataque_z_decolagem", t["z_decolagem"])
				inc("tent_ataque_armou_" + str(t.get("armou", false)))
			if t.get("reach", 0.0) > 0.0:
				add("salto_alcance_mao", t["reach"])
				add("salto_altura_olhos", t["olhos"])
		"bloqueio":
			inc("tent_bloqueio")
			inc("tent_bloqueio_" + str(t.get("resultado", "?")))
			if t.get("bloqueio_ativou", false):
				inc("tent_bloqueio_ativou")


# ------------------------------------------------------------------ Relatório

static func _media(a: Array) -> float:
	if a.is_empty():
		return NAN
	var s := 0.0
	for v in a:
		s += v
	return s / a.size()


static func _pct(a: Array, p: float) -> float:
	if a.is_empty():
		return NAN
	var b := a.duplicate()
	b.sort()
	return b[clampi(int(p * (b.size() - 1)), 0, b.size() - 1)]


func c(g: String, k: String) -> int:
	return contadores.get(g, {}).get(k, 0)


func pct(g: String, k: String, total: String) -> String:
	var t := c(g, total)
	return "-" if t == 0 else "%d%%" % roundi(100.0 * c(g, k) / t)


func lista(g: String, k: String) -> Array:
	return listas.get(g, {}).get(k, [])


func resumo_lista(g: String, k: String) -> String:
	var a := lista(g, k)
	if a.is_empty():
		return "-"
	return "%.2f (p10 %.2f, p90 %.2f, n=%d)" % [_media(a), _pct(a, 0.1), _pct(a, 0.9), a.size()]


func imprimir() -> void:
	for g in contadores.keys():
		print("\n=== %s ===" % g)
		var ks: Array = contadores[g].keys()
		ks.sort()
		var linha := PackedStringArray()
		for k in ks:
			linha.append("%s=%d" % [k, contadores[g][k]])
		print("  " + ", ".join(linha))
		for k in listas.get(g, {}):
			print("  %s: %s" % [k, resumo_lista(g, k)])
		for k in tempos.get(g, {}):
			print("  %s: %.1f s" % [k, tempos[g][k]])
	print("\n=== ESTADOS PRESOS / BOTÕES SEM RESPOSTA ===")
	if bugs.is_empty():
		print("  nenhum")
	for k in bugs:
		print("  %s: %d vezes" % [k, bugs[k]["n"]])
		for e in bugs[k]["exemplos"]:
			print("      " + e)
