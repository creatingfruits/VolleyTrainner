## Testes dos cérebros dos bots na Etapa 3 (4x4 completo): passada e carga do ataque,
## levantamento sem ataque, cobertura do bloqueio, leitura do sinal na defesa, bloqueio duplo,
## saque curto, ajuda ao humano e regra do líbero. Simulações guardadas em cache estático.
extends CasoTeste

const RALLIES_SAQUE := 18
const RALLIES_SINAL := 22
const RALLIES_COBERTURA := 16
const RALLIES_CURTO := 12

static var _cache: Dictionary = {}

var form: Formacao4x4 = load("res://data/formacao_4x4.tres")


## Configuração do nível sem as jogadas combinadas (meia/tempo): estes testes medem a mecânica
## da passada, do bloqueio e dos sinais; as jogadas têm testes próprios (test_jogadas_time.gd).
func _cfg(nivel: String) -> ConfigBot:
	var c := (load("res://data/bot_%s.tres" % nivel) as ConfigBot).duplicate() as ConfigBot
	c.peso_jogada_meia = 0.0
	c.peso_jogada_tempo = 0.0
	c.chance_isca_no_tempo = 0.0
	return c


## Rallies com saque e atletas variados (como no jogo): carga/pico dos ataques e
## levantamentos que caem sem ninguém tocar.
func _saques(nivel: String) -> Dictionary:
	var chave := "saques_" + nivel
	if _cache.has(chave):
		return _cache[chave]
	var cfg := _cfg(nivel)
	var r := {"ataques": 0, "carga_ok": 0, "pico_ok": 0, "set_caiu": 0, "levantamentos": 0}
	var ordem := [2, 3, 1, 0, 6, 7, 5, 4]
	for s in RALLIES_SAQUE:
		var sim := SimuladorRally.new(cfg, cfg, form, s + 7)
		sim.variar_atletas()
		sim.comecar_saque(ordem[s % ordem.size()])
		for _i in 360:
			sim.passo()
		sim.autorizar_saque()
		sim.rodar(15.0)
		var t := sim.toques
		for x in t:
			if x.toque_do_lado == 2:
				r["levantamentos"] += 1
			if x.acao != Atleta.Acao.ATAQUE:
				continue
			r["ataques"] += 1
			if _carga_do_salto(sim, x) >= 0.8:
				r["carga_ok"] += 1
			if _pico_perto(sim, x) <= 0.1:
				r["pico_ok"] += 1
		if not t.is_empty():
			var u: SimuladorRally.Toque = t[t.size() - 1]
			if sim.fim and u.toque_do_lado == 2 and not _cruzou_depois(sim, u.tempo):
				r["set_caiu"] += 1
		sim.liberar()
	_cache[chave] = r
	return r


func _carga_do_salto(sim: SimuladorRally, t: SimuladorRally.Toque) -> float:
	var c := -1.0
	for sj in sim.saltos:
		if sj[0] == t.atleta and sj[1] <= t.tempo:
			c = sj[2]
	return c


func _pico_perto(sim: SimuladorRally, t: SimuladorRally.Toque) -> float:
	var melhor := INF
	for p in sim.picos:
		if p[0] == t.atleta:
			melhor = minf(melhor, absf(p[1] - t.tempo))
	return melhor


func _cruzou_depois(sim: SimuladorRally, tempo: float) -> bool:
	for c in sim.cruzamentos:
		if c[0] > tempo:
			return true
	return false


func _bola_livre(sim: SimuladorRally, rng: RandomNumberGenerator, x := 0.0, z := 0.0) -> void:
	var alvo := Vector3(rng.randf_range(-3.0, 3.0), 0.11, rng.randf_range(3.5, 7.0))
	if z > 0.0:
		alvo = Vector3(x + rng.randf_range(-0.8, 0.8), 0.11, z + rng.randf_range(-0.8, 0.8))
	sim.lancar_bola_livre(Vector3(rng.randf_range(-2.0, 2.0), 2.2, -5.0), alvo, 5.0)


## Ataques do lado 1 (atacantes com disfarce 'disfarce') contra a defesa intermediária do
## lado -1, sem bloqueio: quantas vezes um defensor já estava a menos de 1 m de onde a bola
## desce (abaixo de 1 m de altura) no instante da batida — isso é ter lido o corpo do atacante.
func _defesa(disfarce: float) -> Dictionary:
	var chave := "defesa_%.2f" % disfarce
	if _cache.has(chave):
		return _cache[chave]
	var atac := _cfg("intermediario").duplicate() as ConfigBot
	atac.disfarce_sinais = disfarce
	atac.peso_largada = 0.0
	atac.peso_explorar_bloqueio = 0.0
	atac.chance_segunda = 0.0  # a bola de segunda trocaria o ataque que está sendo medido
	atac.chance_finta = 0.0
	atac.peso_forca_suave = 0.0  # força, efeito e finta mudariam a bola medida
	atac.peso_forca_media = 0.0
	atac.chance_efeito_lado = 0.0
	atac.chance_efeito_baixo = 0.0
	atac.chance_combinacao = 0.0
	atac.chance_decisao_tardia = 0.0
	atac.peso_altura_alta = 0.0
	atac.fuga_bloqueio = 0.0
	atac.amostras_alvo_ataque = 1  # sem escolher brecha: aqui só se mede a leitura do corpo
	var defe := _cfg("intermediario").duplicate() as ConfigBot
	defe.distancia_max_bloqueio = 0.0  # sem bloqueio: mede só a leitura da defesa
	var r := {"ataques": 0, "bem_postos": 0}
	var pos_def: Array[Vector3] = []
	for s in RALLIES_SINAL:
		var sim := SimuladorRally.new(atac, defe, form, s + 500)
		var rng := RandomNumberGenerator.new()
		rng.seed = s + 900
		_bola_livre(sim, rng)
		var atacou := false
		for _i in int(7.0 / SimuladorRally.DT):
			if not sim.passo():
				break
			var t := sim.toques
			if t.is_empty():
				continue
			var u: SimuladorRally.Toque = t[t.size() - 1]
			if not atacou and u.acao == Atleta.Acao.ATAQUE and u.atleta.lado == 1:
				atacou = true
				r["ataques"] += 1
				pos_def.clear()
				for a in sim.atletas:
					if a.lado == -1:
						pos_def.append(a.posicao_fisica())
			elif atacou:
				var b := sim.fisica.posicao
				if u.acao != Atleta.Acao.ATAQUE or b.y < 1.0:
					if u.acao == Atleta.Acao.ATAQUE and b.z < 0.0:
						for p in pos_def:
							if Vector2(p.x - b.x, p.z - b.z).length() < 1.0:
								r["bem_postos"] += 1
								break
					break
		sim.liberar()
	_cache[chave] = r
	return r


## Ataque do lado 1 que volta forte do bloqueio: quem cobre consegue defender?
func _cobertura() -> Dictionary:
	if _cache.has("cobertura"):
		return _cache["cobertura"]
	var cfg := _cfg("intermediario")
	var r := {"bloqueios": 0, "defendidos": 0}
	for s in RALLIES_COBERTURA:
		var sim := SimuladorRally.new(cfg, cfg, form, s + 700)
		var rng := RandomNumberGenerator.new()
		rng.seed = s + 40
		_bola_livre(sim, rng)
		var forcou := false
		for _i in int(7.0 / SimuladorRally.DT):
			if not sim.passo():
				break
			var t := sim.toques
			if forcou or t.is_empty():
				continue
			var u: SimuladorRally.Toque = t[t.size() - 1]
			if u.acao == Atleta.Acao.ATAQUE and u.atleta.lado == 1 and sim.fisica.posicao.z < 0.25:
				# Bloqueio forte que volta para baixo na quadra de quem atacou.
				var vel := Vector3(rng.randf_range(-1.5, 1.5), rng.randf_range(1.0, 2.5), rng.randf_range(2.5, 4.0))
				sim.simular_bloqueio(sim.atletas[4], vel)
				forcou = true
				r["bloqueios"] += 1
		if forcou:
			var t := sim.toques
			var b := t.size() - 1
			for j in t.size():
				if t[j].acao == Atleta.Acao.BLOQUEIO:
					b = j
			if b + 1 < t.size() and t[b + 1].atleta.lado == 1:
				r["defendidos"] += 1
		sim.liberar()
	_cache["cobertura"] = r
	return r


# ---------------------------------------------------------------- Testes

func test_configs_novas_nos_tres_niveis() -> void:
	for nivel in ["iniciante", "intermediario", "avancado"]:
		var c := _cfg(nivel)
		verificar(not c.libero_ataca, "%s: líbero não ataca (regra)" % nivel)
		verificar(c.ajudar_humano, "%s: ajuda o humano (assume bola que ele não vai pegar)" % nivel)
		verificar(c.prazo_ajuda_humano > 0.0, "%s: prazo de ajuda positivo" % nivel)
	verificar(_cfg("iniciante").peso_leitura_sinal < _cfg("avancado").peso_leitura_sinal,
		"avançado lê mais o corpo do atacante")


func test_ataque_com_passada_e_carga_cheia() -> void:
	var r := _saques("intermediario")
	verificar(r["ataques"] >= 10, "houve ataques suficientes (%d)" % r["ataques"])
	# Meta: ≥ 80% (≈ 92% em 96 rallies); a amostra curta do teste tem folga de 5 pontos.
	verificar(r["carga_ok"] >= int(ceil(0.75 * r["ataques"])),
		"carga ≥ 0,8 em ≥ 75%% dos ataques (%d/%d)" % [r["carga_ok"], r["ataques"]])
	verificar(r["pico_ok"] >= int(ceil(0.8 * r["ataques"])),
		"pico do salto a até 0,1 s da batida em ≥ 80%% (%d/%d)" % [r["pico_ok"], r["ataques"]])


func test_levantamento_nao_cai_sem_ninguem() -> void:
	for nivel in ["iniciante", "intermediario"]:
		var r := _saques(nivel)
		verificar(r["set_caiu"] <= int(0.05 * RALLIES_SAQUE) + 1,
			"%s: levantamento caiu sem toque em %d/%d rallies" % [nivel, r["set_caiu"], RALLIES_SAQUE])


func test_cobertura_defende_bola_do_bloqueio() -> void:
	var r := _cobertura()
	verificar(r["bloqueios"] >= 8, "houve bloqueios forçados (%d)" % r["bloqueios"])
	verificar(r["defendidos"] * 2 >= r["bloqueios"],
		"cobertura defende ≥ 50%% das bolas que voltam do bloqueio (%d/%d)" % [r["defendidos"], r["bloqueios"]])


func test_sinal_honesto_e_aprendivel() -> void:
	var honesto := _defesa(0.0)
	var finta := _defesa(1.0)
	var th := float(honesto["bem_postos"]) / maxf(honesto["ataques"], 1)
	var tf := float(finta["bem_postos"]) / maxf(finta["ataques"], 1)
	verificar(honesto["ataques"] >= 15 and finta["ataques"] >= 15,
		"ataques suficientes (%d, %d)" % [honesto["ataques"], finta["ataques"]])
	verificar(th >= tf + 0.15, "defensor bem posto contra sinal honesto (%.0f%%) bem mais que contra finta (%.0f%%)" % [th * 100, tf * 100])


func test_bloqueio_duplo_colado_e_sincronizado() -> void:
	var cfg := _cfg("intermediario").duplicate() as ConfigBot
	cfg.preferencia_bloqueio = ConfigBot.PreferenciaBloqueio.DUPLO
	var duplos := 0
	var sincronos := 0
	var colados := 0
	var longe_da_rede := 0
	var ordem := [2, 3, 1, 0, 6, 7, 5, 4]
	for s in 12:
		var sim := SimuladorRally.new(cfg, cfg, form, s + 7)
		sim.variar_atletas()
		sim.comecar_saque(ordem[s % ordem.size()])
		for _i in 360:
			sim.passo()
		sim.autorizar_saque()
		sim.rodar(12.0)
		for t in sim.toques:
			if t.acao != Atleta.Acao.ATAQUE:
				continue
			var js := []
			for sj in sim.saltos:
				if sj[0].lado != t.atleta.lado and absf(sj[1] - t.tempo) < 0.6:
					js.append(sj)
					if absf(sj[3].z) > 1.2:
						longe_da_rede += 1
			if js.size() < 2:
				continue
			duplos += 1
			if absf(js[0][1] - js[1][1]) <= 0.06:
				sincronos += 1
			if absf(js[0][3].x - js[1][3].x) <= 0.9:
				colados += 1
		sim.liberar()
	verificar(duplos >= 6, "houve bloqueios duplos (%d)" % duplos)
	verificar_igual(longe_da_rede, 0, "ninguém salta para bloquear longe da rede")
	verificar(sincronos * 10 >= duplos * 8, "dupla salta junta (Δt ≤ 0,06 s) em ≥ 80%% (%d/%d)" % [sincronos, duplos])
	verificar(colados * 10 >= duplos * 7, "dupla colada (≤ 0,9 m entre os dois) em ≥ 70%% (%d/%d)" % [colados, duplos])


func test_saque_curto_poucos_aces() -> void:
	var cfg := _cfg("intermediario").duplicate() as ConfigBot
	cfg.chance_saque_curto = 1.0
	cfg.chance_saque_viagem = 0.0
	var aces := 0
	var ordem := [2, 3, 1, 0, 6, 7, 5, 4]
	for s in RALLIES_CURTO:
		var sim := SimuladorRally.new(cfg, cfg, form, s + 300)
		sim.variar_atletas()
		var sacador: Atleta = sim.atletas[ordem[s % ordem.size()]]
		sim.comecar_saque(sacador.id_jogador)
		for _i in 360:
			sim.passo()
		sim.autorizar_saque()
		sim.rodar(4.0)
		var recebeu := false
		for t in sim.toques:
			if t.atleta.lado != sacador.lado:
				recebeu = true
		if not recebeu:
			aces += 1
		sim.liberar()
	verificar(aces * 8 <= RALLIES_CURTO, "saque curto vira ace em ≤ 12,5%% (%d/%d)" % [aces, RALLIES_CURTO])


## Bola na zona do humano (ponta esquerda, parado e sem chamar): sem ajuda os bots deixam;
## com ajudar_humano, um bot vai nela depois do prazo.
func test_ajudar_humano() -> void:
	var tocadas := {}
	for ajuda in [false, true]:
		var cfg := _cfg("intermediario").duplicate() as ConfigBot
		cfg.ajudar_humano = ajuda
		var n := 0
		for s in 8:
			var sim := SimuladorRally.new(cfg, cfg, form, s + 60, 1)
			var rng := RandomNumberGenerator.new()
			rng.seed = s + 3
			_bola_livre(sim, rng, -2.8, 6.0)
			sim.rodar(4.0)
			for t in sim.toques:
				if t.atleta.lado == 1:
					n += 1
					break
			sim.liberar()
		tocadas[ajuda] = n
	verificar(tocadas[false] <= 2, "sem ajuda, bots deixam a bola do humano (%d/8 tocadas)" % tocadas[false])
	verificar(tocadas[true] >= 5, "com ajuda, bots vão na bola do humano (%d/8 tocadas)" % tocadas[true])


func test_libero_nao_ataca() -> void:
	var cfg := _cfg("avancado").duplicate() as ConfigBot
	cfg.peso_bola_fundo = 3.0  # mesmo pedindo bola de fundo, a regra vale
	var ataques_libero := 0
	for s in 10:
		var sim := SimuladorRally.new(cfg, cfg, form, s + 800)
		var rng := RandomNumberGenerator.new()
		rng.seed = s + 5
		_bola_livre(sim, rng)
		sim.rodar(6.0)
		for t in sim.toques:
			if sim.contexto.papel(t.atleta) == ContextoJogo.Papel.LIBERO and \
					(t.acao == Atleta.Acao.ATAQUE or (t.acao == Atleta.Acao.TOQUE and t.posicao.y > 2.3 and t.toque_do_lado == 3)):
				ataques_libero += 1
		sim.liberar()
	verificar_igual(ataques_libero, 0, "líbero nunca ataca acima da rede")


func test_sinais_expostos_para_o_feedback() -> void:
	var cfg := _cfg("intermediario")
	var atacou: CerebroBot = null
	var sim: SimuladorRally = null
	for s in 6:
		if sim != null:
			sim.liberar()
		sim = SimuladorRally.new(cfg, cfg, form, s + 3)
		var rng := RandomNumberGenerator.new()
		rng.seed = s + 11
		_bola_livre(sim, rng)
		sim.rodar(5.0)
		for t in sim.toques:
			if t.acao == Atleta.Acao.ATAQUE:
				atacou = sim.cerebros[t.atleta.id_jogador]
		if atacou != null:
			break
	verificar(atacou != null, "houve ataque")
	if atacou != null:
		var txt := atacou.descrever_sinal()
		verificar(txt.length() > 10, "descrição do sinal em pt-BR: " + txt)
	verificar(CerebroBot.texto_sinal(TaticaBot.TipoAtaque.DIAGONAL, true).contains("diagonal"), "honesto cita a diagonal")
	verificar(CerebroBot.texto_sinal(TaticaBot.TipoAtaque.PARALELA, false).contains("Finta"), "finta é avisada")
	sim.liberar()
