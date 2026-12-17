## Testes do deslocamento humano do atleta (sem teleporte, salto real).
extends CasoTeste

const DT := 1.0 / 120.0


func _novo_atleta() -> Atleta:
	var a := Atleta.new()
	a.config = ConfigAtleta.new()
	a._ready()
	a.definir_limites(AABB(Vector3(-100, 0, -100), Vector3(200, 10, 200)))
	return a


func test_aceleracao_humana_sem_teleporte() -> void:
	var a := _novo_atleta()
	a.direcao_desejada = Vector3.FORWARD
	var tempo_ate_max := -1.0
	for i in 600:
		a.passo(DT)
		var r := Vector2(a.velocidade.x, a.velocidade.z).length()
		if tempo_ate_max < 0.0 and r >= a.config.vel_max_frente - 0.01:
			tempo_ate_max = (i + 1) * DT
	verificar_perto(tempo_ate_max, a.config.vel_max_frente / a.config.aceleracao, 0.05,
		"tempo até a velocidade máxima = v/a")
	verificar(a.posicao_fisica().z < 0.0, "andou para frente (-Z)")
	a.free()


func test_lateral_e_mais_lento_que_frente() -> void:
	var a := _novo_atleta()
	a.direcao_desejada = Vector3.RIGHT
	for i in 600:
		a.passo(DT)
	verificar_perto(a.velocidade.length(), a.config.vel_max_lateral, 0.01, "velocidade lateral máxima")
	a.free()


func test_nao_muda_direcao_no_ar() -> void:
	var a := _novo_atleta()
	a.segurando_salto = true
	a.passo(DT)
	a.segurando_salto = false
	a.passo(DT)
	a.direcao_desejada = Vector3.RIGHT
	for i in 20:
		a.passo(DT)
	verificar_perto(a.velocidade.x, 0.0, 0.001, "sem controle lateral durante o salto")
	a.free()


func test_peixinho_cai_e_levanta() -> void:
	var a := _novo_atleta()
	a.direcao_desejada = Vector3.FORWARD
	verificar(a.iniciar_acao(Atleta.Acao.PEIXINHO), "pode mergulhar do chão")
	var caiu := false
	for i in 400:
		a.passo(DT)
		caiu = caiu or a.estado == Atleta.Estado.CAIDO
	verificar(caiu, "fica caído depois do mergulho")
	verificar_igual(a.estado, Atleta.Estado.CHAO, "levanta depois do tempo de levantar")
	verificar(a.posicao_fisica().z < -1.0, "mergulhou para frente mais de 1 m")
	a.free()
