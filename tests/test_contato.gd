## Testes do contato com a bola e do salto com carga/passada.
extends CasoTeste

const DT := 1.0 / 120.0
var cb: ConfigBola = load("res://data/bola_oficial.tres")
var cq: ConfigQuadra = load("res://data/quadra_oficial.tres")
var cc: ConfigContato = load("res://data/contato_padrao.tres")


func _atleta(pos: Vector3, lado := 1) -> Atleta:
	var a := Atleta.new()
	a.config = ConfigAtleta.new()
	a.lado = lado
	a._ready()
	a.teleportar(pos)
	return a


func test_saques_com_contato_bom_passam_a_rede() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var sim := FisicaBola.new(cb, cq)
	var passaram := 0
	for i in 20:
		var origem := Vector3(rng.randf_range(-3.5, 3.5), 2.65, -10.0)
		var alvo := Vector3(rng.randf_range(-4, 4), sim.raio(), rng.randf_range(1.5, 8.3))
		var v := Contato.mirar_por_cima_da_rede(cb, cq, origem, alvo, rng.randf_range(14, 18))
		sim.lancar(origem, v)
		var r := sim.prever_queda()
		if r["cruzou_dentro"] and not r["tocou_rede"]:
			passaram += 1
	verificar_igual(passaram, 20, "todos os saques flutuantes garantidos passam a rede")


func test_manchete_perfeita_vai_perto_do_alvo() -> void:
	var a := _atleta(Vector3(0, 0, 6))
	a.config.tecnica = 1.0
	var contato := Contato.new(cc, cb, cq, 3)
	var fis := FisicaBola.new(cb, cq)
	var alvo := Vector3(1.0, 0, 1.0)
	a.yaw = rad_to_deg(atan2(-(alvo.x - 0.0), -(alvo.z - 6.0)))
	a.iniciar_acao(Atleta.Acao.MANCHETE)
	fis.lancar(a.ponto_contato(Atleta.Acao.MANCHETE), Vector3(0, -3, 6))
	var res := Contato.Resultado.new()
	verificar(contato.tentar(a, fis, alvo, res), "houve contato com a bola no centro da zona")
	verificar(res.qualidade > 0.9, "qualidade alta no centro da zona")
	fis.lancar(fis.posicao, res.velocidade)
	var queda: Dictionary = fis.prever_queda()
	verificar(Vector2(queda["ponto"].x - alvo.x, queda["ponto"].z - alvo.z).length() < 1.2,
		"bola caiu a menos de 1,2 m do alvo")
	a.free()


func test_bola_fora_da_zona_nao_tem_contato() -> void:
	var a := _atleta(Vector3(0, 0, 6))
	var contato := Contato.new(cc, cb, cq, 3)
	var fis := FisicaBola.new(cb, cq)
	a.iniciar_acao(Atleta.Acao.MANCHETE)
	fis.lancar(Vector3(3, 1, 6), Vector3.ZERO)
	var res := Contato.Resultado.new()
	verificar(not contato.tentar(a, fis, Vector3.ZERO, res), "sem contato com a bola longe")
	a.free()


func _pico_salto(a: Atleta, segurar_passos: int) -> float:
	a.segurando_salto = true
	for i in segurar_passos:
		a.passo(DT)
	a.segurando_salto = false
	var pico := 0.0
	for i in 240:
		a.passo(DT)
		pico = maxf(pico, a.posicao_fisica().y)
	return pico


func test_salto_carregado_e_mais_alto_que_toque_rapido() -> void:
	var a := _atleta(Vector3(0, 0, 5))
	var rapido := _pico_salto(a, 2)
	var carregado := _pico_salto(a, 60)
	verificar_perto(carregado, a.config.impulsao, 0.02, "salto carregado = impulsão máxima")
	verificar(rapido < carregado * 0.7, "toque rápido salta bem menos")
	a.free()


func test_passada_aumenta_o_salto() -> void:
	var a := _atleta(Vector3(0, 0, 8))
	var parado := a.calcular_impulso(1.0, 0.0)
	var correndo := a.calcular_impulso(1.0, a.config.vel_max_frente)
	verificar_perto(correndo / parado, 1.0 + a.config.bonus_passada, 0.001, "bônus da passada")
	a.free()


## O jogador tem mais tolerância no alcance do ataque (bola um pouco longe ainda é batida).
func test_jogador_tem_tolerancia_maior_no_ataque() -> void:
	var cfg: ConfigControles = load("res://data/controles_padrao.tres") if ResourceLoader.exists("res://data/controles_padrao.tres") else ConfigControles.new()
	verificar(cfg.alcance_extra_ataque_m >= 0.6, "alcance extra do ataque do jogador >= 0,6 m")
	var a := _atleta(Vector3(0, 0, 3))
	a.alcance_extra_ataque = cfg.alcance_extra_ataque_m
	var ponto := a.ponto_contato(Atleta.Acao.ATAQUE)
	var cont := Contato.new(cc, cb, cq)
	verificar(cont.qualidade(a, Atleta.Acao.ATAQUE, ponto + Vector3(0, 0.9, 0)) >= 0.0, "bola 0,9 m acima da mão ainda é alcançada")
	a.free()
