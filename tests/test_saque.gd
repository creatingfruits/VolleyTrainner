## Testes dos tipos de saque (por baixo, flutuante, viagem): força na zona ideal,
## força demais/de menos, velocidades, giro da viagem e prévia da trajetória.
extends CasoTeste

const SAQUES := 50
const SEMENTE := 11
## Margem (m) dos alvos até as linhas e faixa de profundidade dos alvos (lado z < 0).
const MARGEM_ALVO := 1.2
const Z_ALVO := Vector2(2.5, 7.8)
## Alvos do teste de precisão (muito perto da rede nenhum saque forte cai; fica a bola de segurança).
const Z_ALVO_PRECISAO := Vector2(3.5, 7.8)
## Saques com força extrema e de velocidade (menos repetições: cada saque resolve a mira).
const SAQUES_EXTREMOS := 30
## Alvos no fundo da quadra (onde o saque sai com a velocidade toda).
const Z_ALVO_FUNDO := Vector2(6.5, 7.8)
## Tempo máximo (ms, no CI sem GPU) de uma prévia da trajetória (antes: >100 ms).
const MS_MAX_PREVIA := 40.0
## Flutuante (com a flutuação de verdade): distância média e máxima (m) da queda até o alvo.
const MEDIA_MAX_QUEDA_FLUTUANTE := 1.5
const PIOR_QUEDA_FLUTUANTE := 3.0

var cb: ConfigBola = load("res://data/bola_oficial.tres")
var cq: ConfigQuadra = load("res://data/quadra_oficial.tres")
var cc: ConfigContato = load("res://data/contato_padrao.tres")


func _sacador() -> Atleta:
	var a := Atleta.new()
	a.config = ConfigAtleta.new()
	a.lado = 1
	a._ready()
	a.teleportar(Vector3(0, 0, cq.meio_comprimento() + 1.0))
	a.yaw = 0.0
	return a


## Saca 'n' vezes com força sorteada na faixa; devolve {dentro, fora, rede, vel}.
func _sacar_varios(tipo: int, forca_min: float, forca_max: float, n := SAQUES, z_alvo := Z_ALVO) -> Dictionary:
	var a := _sacador()
	var contato := Contato.new(cc, cb, cq, SEMENTE)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEMENTE
	var fis := FisicaBola.new(cb, cq)
	var res := Contato.Resultado.new()
	var hw := cq.meia_largura()
	var c := {"dentro": 0, "fora": 0, "rede": 0, "vel": 0.0}
	for i in n:
		a.teleportar(Vector3(rng.randf_range(-3.0, 3.0), 0, cq.meio_comprimento() + 1.0))
		var alvo := Vector3(rng.randf_range(-hw + MARGEM_ALVO, hw - MARGEM_ALVO), 0,
			-rng.randf_range(z_alvo.x, z_alvo.y))
		contato.saque_humano(a, fis, tipo, alvo, rng.randf_range(forca_min, forca_max), res)
		c["vel"] += res.velocidade.length() / n
		var q: Dictionary = fis.prever_queda()
		var p: Vector3 = q["ponto"]
		var na_quadra := absf(p.x) <= hw and p.z <= 0.0 and p.z >= -cq.meio_comprimento()
		if q["tocou_rede"] or not q["cruzou_rede"]:
			c["rede"] += 1
		elif q["cruzou_dentro"] and na_quadra:
			c["dentro"] += 1
		else:
			c["fora"] += 1
	a.free()
	return c


## Zona ideal: ≥ 90% dentro. Força 1: bem mais bolas fora. Força 0,2: bem mais na rede.
func test_forca_na_zona_forte_e_fraca() -> void:
	for tipo in TipoSaque.quantidade():
		var z := Contato.zona_ideal(tipo)
		var nome := Contato.nome(tipo)
		var ideal := _sacar_varios(tipo, z.x, z.y)
		verificar(ideal["dentro"] >= SAQUES * 0.9, "%s na zona ideal: %d/%d dentro (%s)" % [nome, ideal["dentro"], SAQUES, ideal])
		var forte := _sacar_varios(tipo, 1.0, 1.0, SAQUES_EXTREMOS)
		var fora_ideal: float = float(ideal["fora"]) / SAQUES
		verificar(float(forte["fora"]) / SAQUES_EXTREMOS >= fora_ideal + 0.2,
			"%s força 1: mais bolas fora (%s x %s)" % [nome, forte, ideal])
		var fraco := _sacar_varios(tipo, 0.2, 0.2, SAQUES_EXTREMOS)
		var rede_ideal: float = float(ideal["rede"]) / SAQUES
		verificar(float(fraco["rede"]) / SAQUES_EXTREMOS >= rede_ideal + 0.3,
			"%s força 0,2: mais bolas na rede (%s x %s)" % [nome, fraco, ideal])


## Velocidade de saída (m/s) nos saques fundos com força na zona ideal.
func test_faixas_de_velocidade() -> void:
	var faixas := {
		TipoSaque.Tipo.POR_BAIXO: Vector2(11.0, 19.0),
		TipoSaque.Tipo.FLUTUANTE: Vector2(13.0, 20.0),
		TipoSaque.Tipo.VIAGEM: Vector2(24.0, 33.0),
		TipoSaque.Tipo.POR_CIMA: Vector2(21.0, 30.0),
	}
	var medias := {}
	for tipo in TipoSaque.quantidade():
		var z := Contato.zona_ideal(tipo)
		var v: float = _sacar_varios(tipo, z.x, z.y, SAQUES_EXTREMOS, Z_ALVO_FUNDO)["vel"]
		var f: Vector2 = faixas[tipo]
		verificar(v >= f.x and v <= f.y, "%s: velocidade média %.1f m/s fora de %s" % [Contato.nome(tipo), v, f])
		medias[tipo] = v
		verificar(Contato.velocidade_kmh(tipo, 1.0) > Contato.velocidade_kmh(tipo, 0.0), "km/h cresce com a força")
	# Os saques fortes são bem mais rápidos que o flutuante (difícil de receber).
	verificar(medias[TipoSaque.Tipo.VIAGEM] > medias[TipoSaque.Tipo.POR_CIMA], "viagem mais rápido que por cima")
	verificar(medias[TipoSaque.Tipo.POR_CIMA] > medias[TipoSaque.Tipo.FLUTUANTE] + 4.0, "por cima bem mais rápido que flutuante")


## A força escolhida modula a velocidade de verdade (dentro da zona dourada também).
func test_forca_modula_a_velocidade() -> void:
	for tipo in [TipoSaque.Tipo.VIAGEM, TipoSaque.Tipo.POR_CIMA]:
		var z := Contato.zona_ideal(tipo)
		var fraca: float = _sacar_varios(tipo, z.x, z.x, SAQUES_EXTREMOS, Z_ALVO_FUNDO)["vel"]
		var forte: float = _sacar_varios(tipo, z.y, z.y, SAQUES_EXTREMOS, Z_ALVO_FUNDO)["vel"]
		verificar(forte > fraca + 0.8, "%s: força maior = bola mais rápida (%.1f x %.1f)" % [Contato.nome(tipo), fraca, forte])


## Saque com contato perfeito cai perto do alvo e passa a rede (todos os tipos).
func test_cai_onde_mirou() -> void:
	for tipo in TipoSaque.quantidade():
		var a := _sacador()
		var contato := Contato.new(cc, cb, cq, SEMENTE)
		var fis := FisicaBola.new(cb, cq)
		var res := Contato.Resultado.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = SEMENTE
		var z := Contato.zona_ideal(tipo)
		var soma := 0.0
		var pior := 0.0
		var rede := 0
		var hw := cq.meia_largura()
		for i in SAQUES_EXTREMOS:
			a.teleportar(Vector3(rng.randf_range(-3.0, 3.0), 0, cq.meio_comprimento() + 1.0))
			var alvo := Vector3(rng.randf_range(-hw + MARGEM_ALVO, hw - MARGEM_ALVO), 0, -rng.randf_range(Z_ALVO_PRECISAO.x, Z_ALVO_PRECISAO.y))
			a.config.tecnica = 1.0
			contato.saque_humano(a, fis, tipo, alvo, rng.randf_range(z.x, z.y), res)
			res.qualidade = 1.0
			var q: Dictionary = fis.prever_queda()
			var p: Vector3 = q["ponto"]
			var d := Vector2(p.x - alvo.x, p.z - alvo.z).length()
			soma += d / SAQUES_EXTREMOS
			pior = maxf(pior, d)
			if q["tocou_rede"] or not q["cruzou_rede"]:
				rede += 1
		verificar(soma < 1.0, "%s: erro médio %.2f m (limite 1 m)" % [Contato.nome(tipo), soma])
		verificar(pior < 2.0, "%s: pior erro %.2f m" % [Contato.nome(tipo), pior])
		verificar_igual(rede, 0, "%s: todos passam a rede" % Contato.nome(tipo))
		a.free()


## Flutuante de verdade: sem giro, a bola oscila no ar (desvio perceptível no meio do
## voo, em relação à mesma bola sem flutuação) e mesmo assim cai perto do alvo.
func test_flutuante_oscila_e_cai_perto() -> void:
	var a := _sacador()
	var contato := Contato.new(cc, cb, cq, SEMENTE)
	var fis := FisicaBola.new(cb, cq)
	var res := Contato.Resultado.new()
	var t := TipoSaque.dados(TipoSaque.Tipo.FLUTUANTE)
	verificar(t.nome == "FLUTUANTE", "nome claro: FLUTUANTE")
	verificar(t.fator_flutuacao > 4.0, "flutuante amplifica a flutuação")
	var z := Contato.zona_ideal(TipoSaque.Tipo.FLUTUANTE)
	var desvio_medio := 0.0
	var pior_queda := 0.0
	var queda_media := 0.0
	var n := 12
	for i in n:
		contato.saque_humano(a, fis, TipoSaque.Tipo.FLUTUANTE, Vector3(-3.0 + i * 0.5, 0, -4.0 - i * 0.4), (z.x + z.y) * 0.5, res)
		verificar(res.giro.length() == 0.0, "flutuante sem giro")
		verificar(res.fator_flutuacao > 4.0, "resultado leva o fator de flutuação")
		var origem := fis.posicao
		var real := FisicaBola.new(cb, cq)
		var calma := FisicaBola.new(cb, cq)
		real.lancar(origem, res.velocidade, res.giro, res.semente, res.fator_flutuacao)
		calma.lancar(origem, res.velocidade, res.giro, res.semente, 0.0)
		var maximo := 0.0
		for _p in 100:
			real._integrar(cb.dt_fisica)
			calma._integrar(cb.dt_fisica)
			maximo = maxf(maximo, real.posicao.distance_to(calma.posicao))
		desvio_medio += maximo / n
		var alvo := Vector3(-3.0 + i * 0.5, 0, -4.0 - i * 0.4)
		# A bola sai com a flutuação de verdade do tipo: oscila em volta do ponto mirado.
		var p: Vector3 = fis.prever_queda()["ponto"]
		var erro_queda := Vector2(p.x - alvo.x, p.z - alvo.z).length()
		pior_queda = maxf(pior_queda, erro_queda)
		queda_media += erro_queda / n
	verificar(desvio_medio > 0.25, "bola oscila no ar (desvio %.2f m)" % desvio_medio)
	verificar(queda_media < MEDIA_MAX_QUEDA_FLUTUANTE, "cai perto do alvo em média (%.2f m)" % queda_media)
	verificar(pior_queda < PIOR_QUEDA_FLUTUANTE, "nenhum cai longe demais do alvo (%.2f m)" % pior_queda)
	a.free()


## Desempenho: a mira/prévia do saque tem que ser leve (a cada mudança de mira, no celular).
func test_previa_do_saque_e_leve() -> void:
	var a := _sacador()
	for tipo in TipoSaque.quantidade():
		var origem := Contato.ponto_contato_saque(tipo, a)
		var z := Contato.zona_ideal(tipo)
		var pior := 0.0
		for i in 8:
			var s := Time.get_ticks_usec()
			Contato.prever_trajetoria(cb, cq, origem, Vector3(-3.5 + i, 0, -3.0 - i * 0.6), tipo, lerpf(z.x - 0.3, 1.0, i / 7.0))
			pior = maxf(pior, (Time.get_ticks_usec() - s) / 1000.0)
		verificar(pior < MS_MAX_PREVIA, "%s: prévia levou %.1f ms (limite %.0f)" % [Contato.nome(tipo), pior, MS_MAX_PREVIA])
	a.free()


func test_viagem_tem_giro_e_cai_mais() -> void:
	var a := _sacador()
	var contato := Contato.new(cc, cb, cq, SEMENTE)
	var fis := FisicaBola.new(cb, cq)
	var res := Contato.Resultado.new()
	contato.saque_humano(a, fis, TipoSaque.Tipo.VIAGEM, Vector3(0, 0, -6), 0.75, res)
	verificar(res.giro.length() > 0.0, "viagem sai com giro")
	# Mesma velocidade inicial, com e sem o giro: o topspin faz a bola cair antes.
	var com_giro := FisicaBola.new(cb, cq)
	com_giro.lancar(fis.posicao, res.velocidade, res.giro)
	var sem_giro := FisicaBola.new(cb, cq)
	sem_giro.lancar(fis.posicao, res.velocidade, Vector3.ZERO)
	var zc: float = com_giro.prever_queda()["ponto"].z
	var zs: float = sem_giro.prever_queda()["ponto"].z
	verificar(zc > zs + 1.0, "topspin encurta a queda (%.1f x %.1f)" % [zc, zs])
	contato.saque_humano(a, fis, TipoSaque.Tipo.FLUTUANTE, Vector3(0, 0, -6), 0.7, res)
	verificar(res.giro.length() == 0.0, "flutuante sai sem giro")
	a.free()


func test_previa_comeca_na_origem_e_passa_a_rede() -> void:
	var a := _sacador()
	for tipo in TipoSaque.quantidade():
		var origem := Contato.ponto_contato_saque(tipo, a)
		var pts := Contato.prever_trajetoria(cb, cq, origem, Vector3(1.5, 0, -6), tipo, Contato.zona_ideal(tipo).x + 0.05)
		verificar(pts.size() > 5, "prévia tem pontos")
		verificar(pts[0].is_equal_approx(origem), "primeiro ponto = origem")
		var passou := false
		for i in range(1, pts.size()):
			if pts[i - 1].z > 0.0 and pts[i].z <= 0.0:
				var y := lerpf(pts[i - 1].y, pts[i].y, pts[i - 1].z / (pts[i - 1].z - pts[i].z))
				passou = y > cq.altura_rede
		verificar(passou, "%s: prévia passa por cima da rede" % Contato.nome(tipo))
	a.free()


## Fluxo em dois passos: lança, espera a bola descer até a altura de contato e bate.
func test_lancamento_e_batida_no_tempo_certo() -> void:
	var dt := cb.dt_fisica
	for tipo in TipoSaque.quantidade():
		var a := _sacador()
		var contato := Contato.new(cc, cb, cq, SEMENTE)
		var fis := FisicaBola.new(cb, cq)
		var res := Contato.Resultado.new()
		var t_contato := contato.tempo_ate_contato(tipo, a)
		var t_carga := contato.inicio_carga_salto(tipo, a)
		var t_salto := contato.atraso_salto(tipo, a)
		contato.iniciar_saque_humano(a, fis, tipo)
		var t := 0.0
		while t < t_contato - dt * 0.5:
			if t_salto >= 0.0:
				a.segurando_salto = t >= t_carga and t < t_salto
			a.passo(dt)
			fis.passo(dt)
			t += dt
		var y_ideal := Contato.altura_contato(tipo, a)
		verificar_perto(fis.posicao.y, y_ideal, 0.15, "%s: bola na altura do contato" % Contato.nome(tipo))
		if t_salto >= 0.0:
			verificar(not a.no_chao(), "viagem: atleta está no ar na hora do contato")
		contato.bater_saque_humano(a, fis, tipo, Vector3(0, 0, -5), Contato.zona_ideal(tipo).x + 0.1, res)
		verificar(res.qualidade > 0.6, "%s: contato no tempo certo tem qualidade boa (%.2f)" % [Contato.nome(tipo), res.qualidade])
		var q: Dictionary = fis.prever_queda()
		verificar(q["cruzou_rede"] and not q["tocou_rede"], "%s: bola passa a rede" % Contato.nome(tipo))
		a.free()


## Viagem sem pular: a bola ainda sai, mas o contato é ruim.
func test_viagem_sem_pular_tem_contato_ruim() -> void:
	var a := _sacador()
	var contato := Contato.new(cc, cb, cq, SEMENTE)
	var fis := FisicaBola.new(cb, cq)
	var res := Contato.Resultado.new()
	fis.lancar(Contato.ponto_contato_saque(TipoSaque.Tipo.VIAGEM, a), Vector3.ZERO)
	contato.bater_saque_humano(a, fis, TipoSaque.Tipo.VIAGEM, Vector3(0, 0, -5), 0.75, res)
	verificar(res.houve and res.velocidade.length() > 1.0, "bola sai da mão mesmo assim")
	verificar(res.qualidade < 0.3, "qualidade baixa sem pular (%.2f)" % res.qualidade)
	a.free()


func test_assinatura_antiga_dos_bots_continua() -> void:
	var a := _sacador()
	var contato := Contato.new(cc, cb, cq, SEMENTE)
	var fis := FisicaBola.new(cb, cq)
	contato.lancar_saque(a, fis, true)
	verificar(fis.velocidade.y > 0.0, "lançamento antigo sobe")
	verificar_igual(contato.tipo_saque_atual, -1, "tipo deduzido no contato")
	contato.lancar_saque(a, fis, false, TipoSaque.Tipo.POR_BAIXO)
	verificar_igual(contato.tipo_saque_atual, TipoSaque.Tipo.POR_BAIXO, "tipo guardado")
	verificar(Contato.nome(TipoSaque.Tipo.FLUTUANTE) == "FLUTUANTE", "nome claro")
	verificar(Contato.descricao(TipoSaque.Tipo.VIAGEM) != "", "descrição curta")
	a.free()


## A bola que sai do saque do jogador já voa com a flutuação do tipo (antes saía com fator 1
## e só o Modo4x4, relançando, corrigia).
func test_bola_do_saque_humano_sai_com_a_flutuacao_do_tipo() -> void:
	var a := _sacador()
	var contato := Contato.new(cc, cb, cq, SEMENTE)
	var fis := FisicaBola.new(cb, cq)
	var res := Contato.Resultado.new()
	for tipo in [TipoSaque.Tipo.FLUTUANTE, TipoSaque.Tipo.POR_BAIXO]:
		contato.saque_humano(a, fis, tipo, Vector3(0, 0, -5), 0.7, res)
		verificar_igual(fis.fator_flutuacao, TipoSaque.dados(tipo).fator_flutuacao,
			"bola lançada com o fator de flutuação do tipo %d" % tipo)
	a.free()
