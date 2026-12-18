## Testes dos bots com um humano no time: assumir a bola que ele não pega, ler a defesa para
## achar brechas no ataque e cobrir a largada atrás do bloqueio.
extends CasoTeste

var form: Formacao4x4 = load("res://data/formacao_4x4.tres")


func _cfg(nivel: String) -> ConfigBot:
	return (load("res://data/bot_%s.tres" % nivel) as ConfigBot).duplicate()


## Humano parado (sem chamar) na zona da ponta esquerda: com a configuração PADRÃO os bots
## do time assumem a bola (antes ela caía entre eles e o humano).
func test_bots_assumem_bola_do_humano_parado() -> void:
	for nivel in ["iniciante", "intermediario", "avancado"]:
		var cfg := _cfg(nivel)
		var tocadas := 0
		for s in 8:
			var sim := SimuladorRally.new(cfg, cfg, form, s + 60, 1)
			var rng := RandomNumberGenerator.new()
			rng.seed = s + 3
			var alvo := Vector3(-2.8 + rng.randf_range(-0.8, 0.8), 0.11, 6.0 + rng.randf_range(-0.8, 0.8))
			sim.lancar_bola_livre(Vector3(rng.randf_range(-2.0, 2.0), 2.2, -5.0), alvo, 6.0)
			sim.rodar(4.0)
			for t in sim.toques:
				if t.atleta.lado == 1:
					tocadas += 1
					break
			sim.liberar()
		verificar(tocadas >= 6, "%s: bots pegam a bola do humano parado (%d/8)" % [nivel, tocadas])


## O atacante escolhe, entre os alvos do tipo de ataque, um com nota melhor (mais longe dos
## defensores) do que a média dos alvos sorteados às cegas.
func test_ataque_mira_brecha() -> void:
	var cfg := _cfg("avancado")
	var sim := SimuladorRally.new(cfg, cfg, form, 5)
	var atacante: CerebroBot = sim.cerebros[1]
	# Defesa adversária: líbero e pontas espalhados, levantador no bloqueio.
	var pa := Vector3(-3.5, 0, 0.9)
	var soma_escolhido := 0.0
	var soma_cego := 0.0
	var n := 30
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in n:
		# Posições levemente diferentes a cada vez.
		var j := rng.randf_range(-0.8, 0.8)
		sim.atletas[4].teleportar(Vector3(-0.5 + j, 0, -0.6))   # levantador adversário na rede
		sim.atletas[5].teleportar(Vector3(3.0 + j, 0, -5.0))
		sim.atletas[6].teleportar(Vector3(-3.0 - j, 0, -5.2))
		sim.atletas[7].teleportar(Vector3(0.0, 0, -7.0 + j))
		var t: Vector3 = atacante._melhor_alvo_ataque(TaticaBot.TipoAtaque.DIAGONAL, pa)
		soma_escolhido += atacante._nota_alvo(t, pa)
		var cego := TaticaBot.alvo_ataque(TaticaBot.TipoAtaque.DIAGONAL, pa, cfg, sim.quadra, rng)
		soma_cego += atacante._nota_alvo(cego, pa)
	sim.liberar()
	verificar(soma_escolhido > soma_cego + 0.5 * n,
		"alvo escolhido tem nota maior que o sorteado às cegas (%.2f x %.2f)" % [soma_escolhido / n, soma_cego / n])


## Com bloqueio formado, um defensor sobe para o meio (≈ z da cobertura) para pegar a largada;
## sem a cobertura (z = 0) todos ficam no fundo.
func test_cobertura_da_largada_atras_do_bloqueio() -> void:
	var com := _defensor_mais_a_frente(_cfg("intermediario"))
	var sem_cfg := _cfg("intermediario")
	sem_cfg.z_cobertura_largada = 0.0
	var sem := _defensor_mais_a_frente(sem_cfg)
	verificar(com < sem - 0.8, "um defensor sobe para cobrir a largada (z %.1f x %.1f sem cobertura)" % [com, sem])


## Profundidade (m da rede) do defensor de fundo mais adiantado do lado 1 no instante em que o
## lado -1 ataca.
func _defensor_mais_a_frente(cfg: ConfigBot) -> float:
	var melhor := 0.0
	var n := 0
	for s in 6:
		var sim := SimuladorRally.new(cfg, cfg, form, s + 90)
		var rng := RandomNumberGenerator.new()
		rng.seed = s + 7
		# Bola livre para o lado -1: eles recebem, levantam e o lado 1 se organiza para defender.
		sim.lancar_bola_livre(Vector3(rng.randf_range(-2.0, 2.0), 2.2, 5.0),
			Vector3(rng.randf_range(-3.0, 3.0), 0.11, -rng.randf_range(4.0, 7.0)), 5.0)
		var achou := false
		for _i in int(8.0 / SimuladorRally.DT):
			if not sim.passo():
				break
			var t := sim.toques
			if not t.is_empty() and t[t.size() - 1].toque_do_lado == 3 and t[t.size() - 1].atleta.lado == -1 \
					and t[t.size() - 1].acao == Atleta.Acao.ATAQUE:
				achou = true
				break
		if achou:
			var z_min := 99.0
			for a in sim.atletas:
				if a.lado == 1 and sim.contexto.papel(a) != ContextoJogo.Papel.LEVANTADOR:
					z_min = minf(z_min, a.posicao_fisica().z)
			melhor += z_min
			n += 1
		sim.liberar()
	return melhor / maxf(n, 1)
