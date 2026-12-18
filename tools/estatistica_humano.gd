## Compara o time com um humano (proxy lento e impreciso) contra o time só de bots: mesmo CerebroBot,
## mesma configuração. Mede ataque (força, queda no chão, bloqueado) e recepção (qualidade, bola
## deixada cair) de cada lado.
## Uso: godot --headless --path . -s res://tools/estatistica_humano.gd -- [nivel] [rallies] [papel_humano 0-3|-1 = parado]
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var nivel: String = args[0] if args.size() > 0 else "intermediario"
	var n := int(args[1]) if args.size() > 1 else 60
	var papel := int(args[2]) if args.size() > 2 else 0
	var cfg: ConfigBot = load("res://data/bot_%s.tres" % nivel)
	var form: Formacao4x4 = load("res://data/formacao_4x4.tres")
	if args.has("semcob"):
		cfg = cfg.duplicate() as ConfigBot
		cfg.z_cobertura_largada = 0.0
	var proxy := cfg.duplicate() as ConfigBot
	# O "humano": reage tarde, lê mal e corre menos.
	proxy.tempo_reacao = 0.38
	proxy.variacao_reacao = 0.1
	proxy.erro_leitura = 1.3
	proxy.fracao_erro_residual = 0.3
	proxy.fator_velocidade = 0.85
	proxy.tecnica = 0.6
	var st := {1: _novo(), -1: _novo()}
	var ordem := [2, 3, 1, 0, 6, 7, 5, 4]
	var toques := 0
	for r in n:
		var humano := papel if papel >= 0 else 1
		if papel > 3:
			humano = -1
		var sim := SimuladorRally.new(cfg, cfg, form, r + 301, humano, proxy if papel >= 0 else null)
		sim.variar_atletas()
		var sac: int = ordem[r % ordem.size()]
		if sac == humano:
			sac = (sac + 4) % 8
		sim.comecar_saque(sac)
		for _i in 360:
			sim.passo()
		sim.autorizar_saque()
		sim.rodar(25.0)
		toques += sim.toques.size()
		_contar(sim, st)
		sim.liberar()
	print("nivel=%s rallies=%d humano_papel=%d toques/rally=%.1f" % [nivel, n, papel, float(toques) / n])
	for lado in [1, -1]:
		var s: Dictionary = st[lado]
		print("  lado %+d (%s): ataques=%d vel_media=%.1f fortes(>=17)=%d%% forca_forte=%d%% recepcoes=%d boas(>=0.7)=%d%% ruins(<0.4)=%d%% aces_sofridos=%d sem_toque=%d pontos=%d q_ataque=%.2f q_set=%.2f tips_sofridas=%d defendidas=%d%% ataques_fortes_sofridos=%d defendidos=%d%% forcas(0.6/0.8/1.0)=%s largadas=%d 3o(atq/livre)=%d/%d set_sem_3o=%d" % [
			lado, "COM humano" if lado == 1 else "bots", s["ataques"], s["vel"] / maxf(s["ataques"], 1),
			100 * s["fortes"] / maxi(s["ataques"], 1), 100 * s["f_forte"] / maxi(s["ataques"], 1), s["rec"], 100 * s["rec_boa"] / maxi(s["rec"], 1),
			100 * s["rec_ruim"] / maxi(s["rec"], 1), s["aces"], s["sem_toque"], s["pontos"],
			s["q_ataque"] / maxf(s["ataques"], 1), s["q_set"] / maxf(s["sets"], 1), s["tip"], 100 * s["tip_def"] / maxi(s["tip"], 1), s["atq_n"], 100 * s["atq_def"] / maxi(s["atq_n"], 1), str(s["hist"]), s["largadas"], s["t3_atq"], s["t3_livre"], s["set_sem_3"]])
	quit(0)


func _novo() -> Dictionary:
	return {"ataques": 0, "vel": 0.0, "fortes": 0, "rec": 0, "rec_boa": 0, "rec_ruim": 0,
		"sem_toque": 0, "pontos": 0, "q_ataque": 0.0, "largadas": 0, "q_set": 0.0, "sets": 0, "hist": [0, 0, 0, 0], "tip": 0, "tip_def": 0, "atq_def": 0, "atq_n": 0, "aces": 0, "f_forte": 0, "t3_atq": 0, "t3_livre": 0, "set_sem_3": 0}


func _contar(sim: SimuladorRally, st: Dictionary) -> void:
	var t := sim.toques
	for i in t.size():
		var x: SimuladorRally.Toque = t[i]
		var s: Dictionary = st[x.atleta.lado]
		if x.acao == Atleta.Acao.ATAQUE:
			s["ataques"] += 1
			s["vel"] += x.velocidade
			s["q_ataque"] += x.qualidade
			s["hist"][clampi(int(round((x.forca - 0.6) / 0.2)), 0, 3)] += 1
			if x.forca >= 0.95:
				s["f_forte"] += 1
			if x.velocidade >= 17.0:
				s["fortes"] += 1
		if x.toque_do_lado == 2 and x.acao != Atleta.Acao.BLOQUEIO:
			s["sets"] += 1
			s["q_set"] += x.qualidade
		if x.toque_do_lado == 3 and x.acao == Atleta.Acao.TOQUE and x.posicao.y > 2.3:
			s["largadas"] += 1
		if x.toque_do_lado == 3 and x.atleta.lado != 0:
			var d_lado: Dictionary = st[-x.atleta.lado]  # quem defende
			var defendida := i + 1 < t.size() and t[i + 1].atleta.lado != x.atleta.lado
			var fraca := (x.acao == Atleta.Acao.TOQUE and x.posicao.y > 2.3) or (x.acao == Atleta.Acao.ATAQUE and x.velocidade < 9.0)
			if fraca:
				d_lado["tip"] += 1
				if defendida:
					d_lado["tip_def"] += 1
			elif x.acao == Atleta.Acao.ATAQUE:
				d_lado["atq_n"] += 1
				if defendida:
					d_lado["atq_def"] += 1
		if x.toque_do_lado == 3:
			if x.acao == Atleta.Acao.ATAQUE:
				s["t3_atq"] += 1
			else:
				s["t3_livre"] += 1
		if x.toque_do_lado == 2 and x.acao != Atleta.Acao.BLOQUEIO and (i == t.size() - 1 or t[i + 1].atleta.lado != x.atleta.lado):
			s["set_sem_3"] += 1
			if OS.get_cmdline_user_args().has("dbg") and x.atleta.lado == 1:
				var ps := []
				for a in sim.atletas:
					if a.lado == 1:
						ps.append("%d:(%.1f,%.1f)" % [a.id_jogador, a.posicao_fisica().x, a.posicao_fisica().z])
				print("SET sem 3o: setter=%d q=%.2f pos_set=(%.1f,%.1f,%.1f) cai=(%.1f,%.1f) fim=%s %s" % [x.atleta.id_jogador, x.qualidade, x.posicao.x, x.posicao.y, x.posicao.z, sim.fisica.posicao.x, sim.fisica.posicao.z, sim.fim, " ".join(ps)])
		var recebe := x.toque_do_lado == 1 and (x.acao == Atleta.Acao.MANCHETE or x.acao == Atleta.Acao.TOQUE \
			or x.acao == Atleta.Acao.PEIXINHO) and i > 0 and t[i - 1].atleta.lado != x.atleta.lado
		if recebe:
			s["rec"] += 1
			if x.qualidade >= 0.7:
				s["rec_boa"] += 1
			elif x.qualidade < 0.4:
				s["rec_ruim"] += 1
	if t.is_empty():
		return
	if t.size() == 1 and t[0].acao == Atleta.Acao.SAQUE_BATER and sim.fim:
		st[-t[0].atleta.lado]["aces"] += 1
	var u: SimuladorRally.Toque = t[t.size() - 1]
	if sim.fim:
		var cai := sim.fisica.posicao
		var lado_chao := 1 if cai.z > 0.0 else -1
		if lado_chao != u.atleta.lado:
			st[lado_chao]["sem_toque"] += 1
		# Perde quem tem a bola caindo dentro do seu lado; bola fora (ou na própria quadra depois do
		# próprio toque) é erro de quem tocou por último.
		var perdedor := lado_chao
		if not sim.quadra.ponto_dentro(cai, 0.0):
			perdedor = u.atleta.lado
		st[-perdedor]["pontos"] += 1
