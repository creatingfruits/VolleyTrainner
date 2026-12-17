## Testes da física da bola (FisicaBola + ConfigBola).
extends CasoTeste

const CFG_BOLA := preload("res://data/bola_oficial.tres")
const CFG_QUADRA := preload("res://data/quadra_oficial.tres")
const DT := 1.0 / 120.0
const GIRO_TOPSPIN := 2.0 * PI * 7.0 # 7 voltas/s


func _bola(cfg: ConfigBola = CFG_BOLA) -> FisicaBola:
	return FisicaBola.new(cfg, CFG_QUADRA)


## Cópia sem ar (sem arrasto, Magnus e flutuação).
func _cfg_vacuo() -> ConfigBola:
	var c: ConfigBola = CFG_BOLA.duplicate()
	c.cd_baixa_vel = 0.0
	c.cd_alta_vel = 0.0
	c.coef_magnus = 0.0
	c.intensidade_flutuacao = 0.0
	return c


## Roda até um evento (ou tempo máximo). Devolve a máscara somada.
func _rodar_ate(b: FisicaBola, evento: int, max_t := 5.0) -> int:
	var soma := 0
	var t := 0.0
	while t < max_t:
		b.passo(DT)
		t += DT
		soma |= b.eventos
		if b.eventos & evento:
			break
	return soma


func test_queda_livre_sem_ar() -> void:
	var b := _bola(_cfg_vacuo())
	b.lancar(Vector3(0, 10, 3), Vector3.ZERO)
	for i in 120:
		b.passo(DT)
	verificar_perto(b.posicao.y, 10.0 - 0.5 * 9.81 * 1.0, 0.01, "queda livre de 1 s = ½·g·t²")


func test_ataque_70kmh_perde_velocidade_plausivel() -> void:
	# Sem gravidade para isolar o arrasto. Esperado analítico: v1/v0 ≈ exp(−k·Cd·x) ≈ 0,8.
	var c: ConfigBola = CFG_BOLA.duplicate()
	c.gravidade = 0.0
	c.intensidade_flutuacao = 0.0
	var b := _bola(c)
	var v0 := 70.0 / 3.6
	b.lancar(Vector3(0, 3, -4.5), Vector3(0, 0, v0))
	while b.posicao.z < 4.5:
		b.passo(DT)
	var perda := 1.0 - b.velocidade.length() / v0
	verificar(perda > 0.10 and perda < 0.25, "ataque a 70 km/h perde 10–25%% em 9 m (perdeu %.1f%%)" % (perda * 100.0))


func test_topspin_cai_mais_curto() -> void:
	var vel := Vector3(0, sin(deg_to_rad(5.0)), cos(deg_to_rad(5.0))) * 22.0
	var origem := Vector3(0, 3.0, -10.0)
	var sem := _bola()
	sem.lancar(origem, vel, Vector3.ZERO, 1)
	var com := _bola()
	com.lancar(origem, vel, Vector3(GIRO_TOPSPIN, 0, 0), 1)
	var q_sem := sem.prever_queda()
	var q_com := com.prever_queda()
	verificar(q_com["ponto"].z < q_sem["ponto"].z - 1.0,
		"topspin cai pelo menos 1 m antes (%.2f vs %.2f)" % [q_com["ponto"].z, q_sem["ponto"].z])


func _queda_flutuante(intensidade: float, semente: int) -> Vector3:
	var c: ConfigBola = CFG_BOLA.duplicate()
	c.intensidade_flutuacao = intensidade
	var b := _bola(c)
	b.lancar(Vector3(0, 2.6, -9.5), Vector3(0, 3.0, 16.0), Vector3.ZERO, semente)
	return b.prever_queda()["ponto"]


func test_flutuante_deterministico_e_desvia() -> void:
	var a := _queda_flutuante(CFG_BOLA.intensidade_flutuacao, 42)
	var b := _queda_flutuante(CFG_BOLA.intensidade_flutuacao, 42)
	verificar(a.is_equal_approx(b), "mesma semente = mesma queda")
	var desvio := 0.0
	for semente in [1, 2, 3, 4, 5]:
		var com := _queda_flutuante(CFG_BOLA.intensidade_flutuacao, semente)
		var sem := _queda_flutuante(0.0, semente)
		desvio = maxf(desvio, Vector2(com.x - sem.x, com.z - sem.z).length())
	verificar(desvio > 0.03 and desvio < 1.5, "flutuação desvia de cm até ~1 m (máx %.2f m)" % desvio)


func test_quique_altura_e_quadrado_da_restituicao() -> void:
	var b := _bola(_cfg_vacuo())
	var h := 2.0
	b.lancar(Vector3(0, h + b.raio(), 3), Vector3.ZERO)
	_rodar_ate(b, FisicaBola.Evento.TOCOU_CHAO)
	var apice := b.posicao.y
	for i in 240:
		b.passo(DT)
		apice = maxf(apice, b.posicao.y)
	var e := CFG_BOLA.restituicao_chao
	verificar_perto(apice - b.raio(), e * e * h, 0.02, "altura do quique ≈ e²·h")


func test_bola_na_rede_perde_velocidade_e_cai_do_mesmo_lado() -> void:
	var b := _bola()
	b.lancar(Vector3(1, 2.0, -3), Vector3(0, 0.5, 12))
	var soma := _rodar_ate(b, FisicaBola.Evento.TOCOU_REDE)
	verificar(soma & FisicaBola.Evento.TOCOU_REDE, "tocou a rede")
	verificar(b.velocidade.length() < 4.0, "perdeu velocidade (%.2f m/s)" % b.velocidade.length())
	soma = _rodar_ate(b, FisicaBola.Evento.TOCOU_CHAO)
	verificar(soma & FisicaBola.Evento.TOCOU_CHAO, "caiu no chão")
	verificar(b.ponto_chao.z < 0.0, "caiu do mesmo lado (z = %.2f)" % b.ponto_chao.z)
	verificar(not (soma & FisicaBola.Evento.CRUZOU_REDE), "não cruzou a rede")


func test_cruza_acima_da_rede_dentro_das_antenas() -> void:
	var b := _bola()
	b.lancar(Vector3(1, 3.5, -3), Vector3(0, 2, 10))
	var soma := _rodar_ate(b, FisicaBola.Evento.CRUZOU_REDE)
	verificar(soma & FisicaBola.Evento.CRUZOU_REDE, "cruzou a rede")
	verificar(b.cruzou_dentro, "por dentro das antenas")
	verificar_igual(b.sentido_cruzamento, 1, "de z<0 para z>0")
	verificar(not (soma & FisicaBola.Evento.TOCOU_REDE), "sem tocar a rede")


func test_cruza_fora_das_antenas() -> void:
	var b := _bola()
	b.lancar(Vector3(5.6, 4.6, -3), Vector3(0, 0, 10))
	var soma := _rodar_ate(b, FisicaBola.Evento.CRUZOU_REDE)
	verificar(soma & FisicaBola.Evento.CRUZOU_REDE, "cruzou o plano da rede")
	verificar(not b.cruzou_dentro, "fora do espaço de cruzamento")


func test_bola_na_antena() -> void:
	var b := _bola()
	var x := CFG_QUADRA.meia_largura()
	b.lancar(Vector3(x, 3.2, -3), Vector3(0, 0, 12))
	var soma := _rodar_ate(b, FisicaBola.Evento.TOCOU_ANTENA, 1.0)
	verificar(soma & FisicaBola.Evento.TOCOU_ANTENA, "tocou a antena")
	verificar(b.posicao.z < 0.0, "ricocheteou para trás")


func test_bola_no_poste() -> void:
	var b := _bola()
	var x := CFG_QUADRA.meia_largura() + CFG_QUADRA.distancia_postes
	b.lancar(Vector3(x, 1.2, -3), Vector3(0, 1, 10))
	var soma := _rodar_ate(b, FisicaBola.Evento.TOCOU_POSTE, 1.0)
	verificar(soma & FisicaBola.Evento.TOCOU_POSTE, "tocou o poste")


func test_nao_atravessa_rede_a_30ms() -> void:
	for y in [1.6, 2.0, 2.4]:
		var b := _bola()
		b.lancar(Vector3(0, y, -0.2), Vector3(0, 0, 30))
		var soma := _rodar_ate(b, FisicaBola.Evento.TOCOU_REDE, 0.5)
		verificar(soma & FisicaBola.Evento.TOCOU_REDE, "tocou a rede a 30 m/s (y=%.1f)" % y)
		for i in 60:
			b.passo(DT)
		verificar(b.posicao.z < 0.0, "não atravessou (y=%.1f, z=%.2f)" % [y, b.posicao.z])


func test_passa_por_baixo_da_rede() -> void:
	var b := _bola()
	b.lancar(Vector3(0, 0.8, -2), Vector3(0, 2, 8))
	var soma := _rodar_ate(b, FisicaBola.Evento.CRUZOU_REDE, 1.0)
	verificar(not (soma & FisicaBola.Evento.TOCOU_REDE), "abaixo da faixa não há rede")
	verificar(soma & FisicaBola.Evento.CRUZOU_REDE, "cruzou por baixo")
	verificar(not b.cruzou_dentro, "por baixo não vale")


func test_mira_saque_flutuante() -> void:
	var origem := Vector3(0, 2.6, -9.5)
	var alvo := Vector3(2, CFG_BOLA.raio(), 5)
	var semente := 7
	var inicio := Time.get_ticks_usec()
	var vel := FisicaBola.resolver_lancamento(CFG_BOLA, CFG_QUADRA, origem, alvo, 16.0, Vector3.ZERO, semente)
	var ms := (Time.get_ticks_usec() - inicio) / 1000.0
	print("        mira flutuante: %.1f ms" % ms)
	verificar_perto(vel.length(), 16.0, 0.001, "velocidade pedida")
	var b := _bola()
	b.lancar(origem, vel, Vector3.ZERO, semente)
	var q := b.prever_queda()
	var erro := Vector2(q["ponto"].x - alvo.x, q["ponto"].z - alvo.z).length()
	verificar(q["caiu"] and erro < 0.03, "cai a < 3 cm do alvo (erro %.3f m)" % erro)
	verificar(q["cruzou_rede"] and q["cruzou_dentro"] and not q["tocou_rede"], "passa a rede")


func test_mira_levantamento_por_altura() -> void:
	var origem := Vector3(0.5, 2.3, 0.6)
	var alvo := Vector3(-3.5, CFG_BOLA.raio(), 1.0)
	var vel := FisicaBola.resolver_por_altura(CFG_BOLA, CFG_QUADRA, origem, alvo, 5.0)
	var b := _bola()
	b.lancar(origem, vel)
	var apice := 0.0
	var soma := 0
	while not (soma & FisicaBola.Evento.TOCOU_CHAO):
		b.passo(DT)
		soma |= b.eventos
		apice = maxf(apice, b.posicao.y)
	var erro := Vector2(b.ponto_chao.x - alvo.x, b.ponto_chao.z - alvo.z).length()
	verificar(erro < 0.03, "levantamento cai a < 3 cm do alvo (erro %.3f m)" % erro)
	verificar_perto(apice, 5.0, 0.03, "ápice na altura pedida")


func test_ponto_dentro_linha_conta() -> void:
	var r := CFG_BOLA.raio()
	var borda := CFG_QUADRA.meia_largura()
	verificar(CFG_QUADRA.ponto_dentro(Vector3(borda, 0, 3)), "em cima da linha = dentro")
	verificar(CFG_QUADRA.ponto_dentro(Vector3(borda + r - 0.001, 0, 3), r), "bola encostando na linha = dentro")
	verificar(not CFG_QUADRA.ponto_dentro(Vector3(borda + r + 0.01, 0, 3), r), "fora da linha = fora")
	verificar(not CFG_QUADRA.ponto_dentro(Vector3(0, 0, CFG_QUADRA.meio_comprimento() + 0.2), r), "fundo = fora")
