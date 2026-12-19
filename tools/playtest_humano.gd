## Playtest automático: um "humano de mentira" (tools/playtest/humano.gd) joga a cena
## real do jogo SÓ pelo touch (joystick, olhar, botões), em cada papel e cenário,
## e imprime uma tabela de métricas + estados presos encontrados.
##
## Uso (rápido, sem tela; --fixed-fps faz cada quadro valer 1/120 s e roda o mais rápido possível):
##   godot --headless --path . --fixed-fps 120 -s res://tools/playtest_humano.gd -- [opções]
## Opções: pontos=30 sets=12 semente=1 cenarios=partida,levantamento,botoes papeis=0,1,2,3 habilidade=0.6
##   transicao=1.0 (chance de ir para a rede depois do 1º toque) pedido_auto=1 (pedir a bola correndo)
## Sai com código 1 se encontrar estado preso (botão que para de funcionar etc.).
extends SceneTree

const Humano := preload("res://tools/playtest/humano.gd")
const Metricas := preload("res://tools/playtest/metricas.gd")
const TEMPO_MAX_POR_RODADA := 600.0

var opts := {"pontos": "30", "sets": "12", "semente": "1", "cenarios": "partida,levantamento,botoes",
	"papeis": "0,1,2,3", "habilidade": "0.6", "transicao": "1.0", "pedido_auto": "1"}
var m := Metricas.new()
var _semente := 1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	_semente = int(opts["semente"])
	Sessao.autojogo = false
	Sessao.dificuldade = 1
	Sessao.botoes_avancados = true  # o humano simulado escolhe altura/golpe pelos botões pequenos
	_rodar.call_deferred()


func _rodar() -> void:
	var t0 := Time.get_ticks_msec()
	var cenarios: PackedStringArray = opts["cenarios"].split(",")
	var papeis: Array = Array(opts["papeis"].split(",")).map(func(x): return int(x))
	if "partida" in cenarios:
		for p in papeis:
			await _jogar("partida", p, int(opts["pontos"]), {})
	if "levantamento" in cenarios:
		for op in [Modo4x4.LEV_ESQUERDA, Modo4x4.LEV_DIREITA, Modo4x4.LEV_FUNDO, Modo4x4.LEV_PASSAR]:
			for alt in 3:
				await _jogar("levantamento", ContextoJogo.Papel.LEVANTADOR, -1,
					{"opcao_lev": op, "altura_lev": alt, "sets": int(opts["sets"])})
	if "carga" in cenarios:
		# Ataque: segurar ATAQUE pouco (toque rápido) x muito (carga cheia), mesmo atacante.
		for faixa in [Vector2(0.04, 0.1), Vector2(0.35, 0.5)]:
			await _jogar("carga", ContextoJogo.Papel.PONTA_ESQUERDA, int(opts["pontos"]), {"carga_ataque_s": faixa})
	if "botoes" in cenarios:
		for p in [ContextoJogo.Papel.LEVANTADOR, ContextoJogo.Papel.PONTA_ESQUERDA]:
			await _jogar("botoes", p, int(opts["pontos"]), {})
	m.imprimir()
	_tabela()
	print("\ntempo real: %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit(1 if not m.bugs.is_empty() else 0)


## Joga até 'pontos' pontos (ou 'sets' levantamentos), recriando a cena quando a partida acaba.
func _jogar(cenario: String, papel: int, pontos: int, extra: Dictionary) -> void:
	var nomes := ["levantador", "ponta_esq", "ponta_dir", "libero"]
	var g := "%s/%s" % [cenario, nomes[papel]]
	if cenario == "carga":
		g = "carga/segura_%.2f-%.2fs" % [extra["carga_ataque_s"].x, extra["carga_ataque_s"].y]
	if cenario == "levantamento":
		g = "lev/%s/%s" % [["frente(esq)", "costas(dir)", "fundo", "", "2a_bola"][extra["opcao_lev"]],
			["rapida", "media", "alta"][extra["altura_lev"]]]
	m.grupo = g
	Sessao.papel_jogador = papel
	var tempo_total := 0.0
	while true:
		var cena: Node = load("res://scenes/jogo.tscn").instantiate()
		root.add_child(cena)
		var h: Node = Humano.new()
		h.cenario = cenario
		h.habilidade = float(opts["habilidade"])
		h.transicao = float(opts["transicao"])
		cena.controles_cfg.pedido_bola_automatico = opts["pedido_auto"] == "1"
		for k in extra:
			if k in h:
				h.set(k, extra[k])
		cena.add_child(h)
		_semente += 1
		h.configurar(cena, m, _semente)
		cena.modo.contato.rng.seed = _semente * 7919
		var fim := [false]
		cena.modo.partida_acabou.connect(func(_r): fim[0] = true)
		if opts.has("verbose"):
			cena.modo.arbitro.ponto.connect(func(_v, _mo, d): print("[%s t=%.0f ts=%.2f] %s" % [g, cena.modo.tempo, Engine.time_scale, d]))
		while not fim[0] and cena.modo.tempo < TEMPO_MAX_POR_RODADA:
			await physics_frame
			if pontos > 0 and m.c(g, "pontos") >= pontos:
				break
			if pontos < 0 and m.c(g, "lev_total") >= int(extra.get("sets", 12)):
				break
		tempo_total += cena.modo.tempo
		var acabou := (pontos > 0 and m.c(g, "pontos") >= pontos) \
			or (pontos < 0 and m.c(g, "lev_total") >= int(extra.get("sets", 12)))
		cena.queue_free()
		await process_frame
		Engine.time_scale = 1.0
		if acabou or tempo_total > TEMPO_MAX_POR_RODADA * 3:
			break
	m.add_tempo("tempo_de_jogo", tempo_total)


func _tabela() -> void:
	print("\n================ TABELA RESUMO ================")
	print("%-26s %6s %6s %8s %8s %8s %8s %8s" % ["grupo", "pontos", "ganhos", "recepA", "recepB+", "ataques", "atq_dentro", "bloq_toq"])
	for g in m.contadores.keys():
		var rec := m.c(g, "recep_total")
		print("%-26s %6d %6s %8s %8s %8d %8s %8d" % [g, m.c(g, "pontos"), m.pct(g, "pontos_ganhos", "pontos"),
			m.pct(g, "recep_A", "recep_total"),
			"-" if rec == 0 else "%d%%" % roundi(100.0 * (m.c(g, "recep_A") + m.c(g, "recep_B")) / rec),
			m.c(g, "ataque_total"), m.pct(g, "ataque_dentro", "ataque_total"), m.c(g, "bloqueio_toques")])
	print("\nLevantamento (jogador levantador):")
	print("%-26s %5s %9s %9s %10s %9s %9s" % ["opção/altura", "sets", "erro_m", "ápice", "erro_ápice", "atacado", "falta"])
	for g in m.contadores.keys():
		if m.c(g, "lev_total") == 0:
			continue
		var faltas := m.c(g, "lev_falta_CONDUCAO") + m.c(g, "lev_falta_DOIS_TOQUES") + m.c(g, "lev_falta_QUATRO_TOQUES")
		print("%-26s %5d %9.2f %9.2f %10.2f %9s %8d%%" % [g, m.c(g, "lev_total"),
			Metricas._media(m.lista(g, "lev_erro_alvo_m")), Metricas._media(m.lista(g, "lev_apice") if not m.lista(g, "lev_apice").is_empty() else m.lista(g, "seg_bola_apice")),
			Metricas._media(m.lista(g, "lev_erro_apice")), m.pct(g, "lev_atacado", "lev_total"),
			roundi(100.0 * faltas / m.c(g, "lev_total"))])
