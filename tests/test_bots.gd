## Testes dos cérebros dos bots (4x4) com o simulador de rally sem gráficos.
## As simulações mais caras rodam uma vez só e ficam guardadas (cache estático).
extends CasoTeste

const RALLIES_LIVRES := 30
const RALLIES_SAQUE := 16

static var _livres: Dictionary = {}
static var _saques: Dictionary = {}

var form: Formacao4x4 = load("res://data/formacao_4x4.tres")


func _cfg(nivel: String) -> ConfigBot:
	return load("res://data/bot_%s.tres" % nivel)


## Bola de graça lançada do lado -1 para o lado 1: quantas viram recepção → levantamento →
## ataque passando a rede (todos do lado 1, sem 4 toques). Também mede a velocidade máxima.
func _rodar_livres(nivel: String, n: int) -> Dictionary:
	var chave := "%s_%d" % [nivel, n]
	if _livres.has(chave):
		return _livres[chave]
	var cfg := _cfg(nivel).duplicate() as ConfigBot
	cfg.chance_segunda = 0.0  # aqui se mede a construção de 3 toques; a bola de segunda tem teste próprio
	var sucesso := 0
	var vmax := 0.0
	var max_toques := 0
	for s in n:
		var sim := SimuladorRally.new(cfg, cfg, form, s + 1)
		var rng := RandomNumberGenerator.new()
		rng.seed = s + 100
		var alvo := Vector3(rng.randf_range(-3.5, 3.5), 0.11, rng.randf_range(3.0, 7.5))
		sim.lancar_bola_livre(Vector3(rng.randf_range(-2.0, 2.0), 2.2, -5.0), alvo, 5.0)
		sim.rodar(8.0)
		if _virou_ataque(sim):
			sucesso += 1
		vmax = maxf(vmax, sim.vel_max_horizontal)
		max_toques = maxi(max_toques, sim.max_toques_seguidos)
		sim.liberar()
	var r := {"sucesso": sucesso, "n": n, "vmax": vmax, "max_toques": max_toques}
	_livres[chave] = r
	return r


func _virou_ataque(sim: SimuladorRally) -> bool:
	var t := sim.toques
	if t.size() < 3:
		return false
	for i in 3:
		if t[i].atleta.lado != 1:
			return false
	if t[0].atleta == t[1].atleta or t[1].atleta == t[2].atleta:
		return false
	if not (t[2].acao == Atleta.Acao.ATAQUE or t[2].acao == Atleta.Acao.TOQUE):
		return false
	for c in sim.cruzamentos:
		if c[0] > t[2].tempo and c[1] == -1:
			return true
	# Ataque que o bloqueio adversário pegou antes de cruzar também foi construído.
	for x in t:
		if x.tempo > t[2].tempo and x.atleta.lado == -1 and x.acao == Atleta.Acao.BLOQUEIO:
			return true
	return false


## Rallies completos com saque (os dois times bots). Junta dados de ataque, salto e bloqueio.
func _rodar_saques() -> Dictionary:
	if not _saques.is_empty():
		return _saques
	var cfg := _cfg("intermediario")
	var ataques := 0
	var picos_ok := 0
	var com_bloqueio := 0
	var perto := 0
	var vmax := 0.0
	var max_toques := 0
	var saques_ok := 0
	var ordem := [2, 3, 1, 0, 6, 7, 5, 4]
	for s in RALLIES_SAQUE:
		var sim := SimuladorRally.new(cfg, cfg, form, s + 7)
		sim.comecar_saque(ordem[s % ordem.size()])
		for _i in 360:
			sim.passo()
		sim.autorizar_saque()
		sim.rodar(20.0)
		if not sim.toques.is_empty() and sim.toques[0].acao == Atleta.Acao.SAQUE_BATER:
			saques_ok += 1
		for t in sim.toques:
			if t.acao != Atleta.Acao.ATAQUE:
				continue
			ataques += 1
			if _pico_perto(sim, t) <= 0.15:
				picos_ok += 1
			if absf(t.posicao.z) < 2.0:
				perto += 1
				if _adversario_saltou(sim, t):
					com_bloqueio += 1
		vmax = maxf(vmax, sim.vel_max_horizontal)
		max_toques = maxi(max_toques, sim.max_toques_seguidos)
		sim.liberar()
	_saques = {"ataques": ataques, "picos_ok": picos_ok, "com_bloqueio": com_bloqueio, "perto": perto,
		"vmax": vmax, "max_toques": max_toques, "saques_ok": saques_ok}
	return _saques


func _pico_perto(sim: SimuladorRally, t: SimuladorRally.Toque) -> float:
	var melhor := INF
	for p in sim.picos:
		if p[0] == t.atleta:
			melhor = minf(melhor, absf(p[1] - t.tempo))
	return melhor


func _adversario_saltou(sim: SimuladorRally, t: SimuladorRally.Toque) -> bool:
	for sj in sim.saltos:
		if sj[0].lado != t.atleta.lado and absf(sj[1] - t.tempo) < 0.5:
			return true
	return false


# ---------------------------------------------------------------- Testes

func test_arquivos_dos_bots_carregam() -> void:
	for nivel in ["iniciante", "intermediario", "avancado"]:
		verificar(_cfg(nivel) is ConfigBot, "bot_%s.tres carrega" % nivel)
	verificar(form is Formacao4x4, "formacao_4x4.tres carrega")
	verificar(_cfg("iniciante").tempo_reacao > _cfg("avancado").tempo_reacao, "iniciante reage mais devagar")
	verificar(_cfg("iniciante").disfarce_sinais < _cfg("avancado").disfarce_sinais, "iniciante tem sinais mais honestos")


func test_formacao_espelha_para_o_outro_lado() -> void:
	var p := form.posicao(form.recepcao, ContextoJogo.Papel.PONTA_ESQUERDA, 1)
	var q := form.posicao(form.recepcao, ContextoJogo.Papel.PONTA_ESQUERDA, -1)
	verificar(p.x < 0.0 and p.z > 0.0, "ponta esquerda do lado 1 fica em x<0, z>0")
	verificar_perto(q.x, -p.x, 0.001, "lado -1 espelha x")
	verificar_perto(q.z, -p.z, 0.001, "lado -1 espelha z")
	verificar_igual(form.papel_sacador(0), ContextoJogo.Papel.PONTA_DIREITA, "primeiro sacador é o ponta direita")
	verificar_igual(form.papel_sacador(4), ContextoJogo.Papel.PONTA_DIREITA, "ordem de saque repete")


func test_alvo_do_levantamento_passa_no_ponto_de_ataque() -> void:
	var cb: ConfigBola = load("res://data/bola_oficial.tres")
	var cq: ConfigQuadra = load("res://data/quadra_oficial.tres")
	var origem := Vector3(1.0, 1.9, 1.2)
	var pa := Vector3(-3.5, 0, 0.9)
	var alvo := TaticaBot.alvo_levantamento(origem, pa, 2.9, 5.0, 0.11)
	var sim := FisicaBola.new(cb, cq)
	sim.lancar(origem, FisicaBola.resolver_por_altura(cb, cq, origem, alvo, 5.0))
	var leitura := LeituraBola.new()
	leitura.ler(sim, 0.0)
	var i := leitura.indice_descendo_ate(2.9, 0)
	verificar(i > 0, "levantamento desce pela altura do ataque")
	var p := leitura.pos[i]
	verificar(Vector2(p.x - pa.x, p.z - pa.z).length() < 0.9, "bola desce a menos de 0,9 m do ponto de ataque (%s)" % p)


func test_bola_livre_vira_ataque_intermediario() -> void:
	var r := _rodar_livres("intermediario", RALLIES_LIVRES)
	verificar(r["sucesso"] >= int(0.6 * RALLIES_LIVRES),
		"recepção → levantamento → ataque em ≥ 60%% (obtido %d/%d)" % [r["sucesso"], r["n"]])


func test_avancado_joga_melhor_que_iniciante() -> void:
	var ini := _rodar_livres("iniciante", 30)
	var ava := _rodar_livres("avancado", 30)
	verificar(ava["sucesso"] >= ini["sucesso"],
		"avançado (%d/30) constrói pelo menos tantos ataques quanto o iniciante (%d/30)" % [ava["sucesso"], ini["sucesso"]])


func test_bots_nao_teleportam() -> void:
	var c := ConfigAtleta.new()
	var limite := maxf(c.vel_max_frente, c.vel_peixinho) + 0.05
	var r := _rodar_livres("intermediario", RALLIES_LIVRES)
	var s := _rodar_saques()
	verificar(r["vmax"] <= limite, "velocidade máxima nos rallies livres %.2f ≤ %.2f" % [r["vmax"], limite])
	verificar(s["vmax"] <= limite, "velocidade máxima nos rallies com saque %.2f ≤ %.2f" % [s["vmax"], limite])


func test_nenhum_time_da_quatro_toques() -> void:
	verificar(_rodar_livres("intermediario", RALLIES_LIVRES)["max_toques"] <= 3, "no máximo 3 toques (livres)")
	verificar(_rodar_saques()["max_toques"] <= 3, "no máximo 3 toques (com saque)")


func test_bots_sacam() -> void:
	var s := _rodar_saques()
	verificar_igual(s["saques_ok"], RALLIES_SAQUE, "todo saque autorizado vira batida do sacador")


func test_pico_do_salto_coincide_com_o_ataque() -> void:
	var s := _rodar_saques()
	verificar(s["ataques"] >= 6, "houve ataques suficientes (%d)" % s["ataques"])
	verificar(s["picos_ok"] >= int(ceil(0.85 * s["ataques"])),
		"pico do salto a até 0,15 s da batida em ≥ 85%% (%d/%d)" % [s["picos_ok"], s["ataques"]])


func test_bloqueio_salta_contra_ataque_perto_da_rede() -> void:
	var s := _rodar_saques()
	var perto: int = s["perto"]
	verificar(perto >= 4, "houve ataques perto da rede (%d)" % perto)
	verificar(s["com_bloqueio"] >= int(0.7 * perto),
		"adversário salta para bloquear em ≥ 70%% dos ataques (%d/%d)" % [s["com_bloqueio"], perto])
