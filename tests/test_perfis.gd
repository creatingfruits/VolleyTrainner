## Testes dos perfis dos atletas: atributos, humores (ajustes no ConfigBot), cansaço e
## os pontos de atributo do jogador.
extends CasoTeste

const PERFIS := preload("res://data/perfis_padrao.tres")
const BOT := preload("res://data/bot_intermediario.tres")


func test_sorteio_reprodutivel_e_dentro_das_faixas() -> void:
	for papel in 4:
		var a := PerfilAtleta.sortear(papel, PERFIS, 123 + papel)
		var b := PerfilAtleta.sortear(papel, PERFIS, 123 + papel)
		verificar_igual(a.altura_m, b.altura_m, "mesma semente, mesma altura")
		verificar_igual(a.humor, b.humor, "mesma semente, mesmo humor")
		verificar(papel in PerfilAtleta.HUMORES[a.humor]["papeis"], "humor %s serve para o papel %d" % [a.humor, papel])
		for k in PerfilAtleta.ATRIBUTOS:
			var v: float = a.get(k)
			verificar(v >= PERFIS.faixa_sorteio.x and v <= PERFIS.faixa_sorteio.y, "%s dentro da faixa" % k)


func test_cada_papel_tem_varios_humores() -> void:
	verificar(PerfilAtleta.humores_do_papel(ContextoJogo.Papel.LEVANTADOR).size() >= 5, "levantador: padrão, agressivo, inseguro, tático...")
	verificar(PerfilAtleta.humores_do_papel(ContextoJogo.Papel.PONTA_ESQUERDA).size() >= 3, "pontas com humores próprios")
	verificar(PerfilAtleta.humores_do_papel(ContextoJogo.Papel.LIBERO).size() >= 3, "líbero com humores próprios")
	var cores := {}
	for h in PerfilAtleta.HUMORES:
		cores[PerfilAtleta.cor_humor(h).to_html()] = true
	verificar_igual(cores.size(), PerfilAtleta.HUMORES.size(), "cada humor tem uma cor diferente")


func test_atributos_mudam_o_corpo() -> void:
	var fraco := PerfilAtleta.new()
	fraco.forca = 0.0
	fraco.pulo = 0.0
	fraco.velocidade = 0.0
	var forte := PerfilAtleta.new()
	forte.forca = 1.0
	forte.pulo = 1.0
	forte.velocidade = 1.0
	forte.altura_m = 2.0
	var cf := ConfigAtleta.new()
	var cF := ConfigAtleta.new()
	fraco.aplicar(cf, PERFIS, false, ContextoJogo.Papel.PONTA_ESQUERDA)
	forte.aplicar(cF, PERFIS, false, ContextoJogo.Papel.PONTA_ESQUERDA)
	verificar(cF.ataque_kmh_max > cf.ataque_kmh_max, "força: ataque mais forte")
	verificar(cF.saque_kmh_max > cf.saque_kmh_max, "força: saque mais forte")
	verificar(cF.impulsao > cf.impulsao, "pulo: salta mais")
	verificar(cF.vel_max_frente > cf.vel_max_frente, "velocidade: corre mais")
	verificar(cF.alcance_em_pe() > cf.alcance_em_pe(), "altura: alcança mais (bloqueio)")


func test_humor_ajusta_config_do_bot_sem_mexer_no_original() -> void:
	var p := PerfilAtleta.new()
	p.humor = &"AGRESSIVO"
	var c := p.config_bot(BOT, PERFIS)
	verificar(c != BOT, "humor gera uma cópia")
	verificar(c.chance_segunda > BOT.chance_segunda, "agressivo passa mais de segunda")
	verificar(c.chance_atacar_segunda > 0.0, "agressivo ataca a segunda")
	verificar_igual(BOT.chance_atacar_segunda, 0.0, "o nível de dificuldade fica intacto")
	p.humor = &"INSEGURO"
	verificar(p.config_bot(BOT, PERFIS).peso_eficiencia > BOT.peso_eficiencia, "inseguro pesa quem acerta mais")
	p.humor = &"VOADOR"
	var v := p.config_bot(BOT, PERFIS, ContextoJogo.Papel.LIBERO)
	verificar(v.folga_prefere_peixinho > 0.0 and v.altura_max_peixinho > BOT.altura_max_peixinho, "voador mergulha mais")
	p.humor = &"PADRAO"
	verificar(p.config_bot(BOT, PERFIS) == BOT, "padrão usa o nível sem mudança")
	for h in PERFIS.ajustes_humor:
		p.humor = StringName(h)
		for k: String in PERFIS.ajustes_humor[h]:
			verificar(k.trim_prefix("*") in BOT, "%s: ConfigBot tem '%s'" % [h, k])


func test_cansaco_deixa_mais_lento_e_recupera() -> void:
	var a := Atleta.new()
	a.config = ConfigAtleta.new()
	a.perfil = PerfilAtleta.new()
	a.preparar_cansaco(PERFIS)
	var v0 := a.config.vel_max_frente
	var i0 := a.config.impulsao
	var f0 := a.config.ataque_kmh_max
	a.velocidade = Vector3(0, 0, -v0)
	for i in 120 * 20:
		a.desgastar(1.0 / 120.0)  # 20 s correndo no máximo
	verificar(a.cansaco > 0.3, "rally longo cansa (%.2f)" % a.cansaco)
	verificar(a.config.vel_max_frente < v0, "cansado corre menos")
	verificar(a.config.impulsao < i0, "cansado salta menos")
	verificar(a.config.ataque_kmh_max < f0, "cansado bate mais fraco")
	var c := a.cansaco
	a.recuperar(PERFIS.recuperacao_ponto)
	verificar(a.cansaco < c, "descansa entre os pontos")
	a.recuperar(1.0)
	verificar_perto(a.config.vel_max_frente, v0, 0.001, "descansado volta ao normal")
	a.free()


func test_folego_cansa_menos() -> void:
	var cansacos := []
	for folego in [0.0, 1.0]:
		var a := Atleta.new()
		a.config = ConfigAtleta.new()
		a.perfil = PerfilAtleta.new()
		a.perfil.folego = folego
		a.preparar_cansaco(PERFIS)
		for i in 120 * 10:
			a.desgastar(1.0 / 120.0)
		cansacos.append(a.cansaco)
		a.free()
	verificar(cansacos[1] < cansacos[0], "fôlego alto cansa menos (%.2f < %.2f)" % [cansacos[1], cansacos[0]])


func test_pontos_de_atributo_do_jogador() -> void:
	var antes := [Sessao.atleta_forca, Sessao.atleta_pulo, Sessao.atleta_velocidade, Sessao.atleta_folego]
	Sessao.definir("atleta_forca", 0.5)
	Sessao.definir("atleta_pulo", 0.5)
	Sessao.definir("atleta_velocidade", 0.5)
	Sessao.definir("atleta_folego", 0.5)
	Sessao.definir("atleta_forca", 1.0)
	Sessao.definir("atleta_pulo", 1.0)
	var soma := Sessao.atleta_forca + Sessao.atleta_pulo + Sessao.atleta_velocidade + Sessao.atleta_folego
	verificar(soma <= Sessao.PONTOS_ATRIBUTOS + 0.001, "a soma não passa do limite (%.2f)" % soma)
	verificar_perto(Sessao.atleta_pulo, 1.0, 0.001, "o atributo mexido fica com o valor pedido")
	verificar(Sessao.atleta_velocidade < 0.5, "os outros cederam pontos")
	Sessao.atleta_forca = antes[0]
	Sessao.atleta_pulo = antes[1]
	Sessao.atleta_velocidade = antes[2]
	Sessao.atleta_folego = antes[3]


func test_sets_da_partida() -> void:
	var antes := Sessao.sets_partida
	Sessao.definir("sets_partida", 2)
	verificar_igual(Sessao.sets_partida, 5, "opção 2 = melhor de 5")
	verificar_igual((Sessao.sets_partida + 1) / 2, 3, "melhor de 5: vence quem fizer 3 sets")
	Sessao.sets_partida = antes
