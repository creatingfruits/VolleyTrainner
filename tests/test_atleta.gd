## Testes do deslocamento humano do atleta (sem teleporte, salto real).
extends CasoTeste

const DT := 1.0 / 120.0


func _novo_atleta() -> AtletaJogador:
	var a := AtletaJogador.new()
	a.atleta = ConfigAtleta.new()
	a.controles = ConfigControles.new()
	a.limite_z_max = 100.0
	a.limite_z_min = -100.0
	a._ready()
	return a


func test_salto_atinge_a_impulsao_configurada() -> void:
	var a := _novo_atleta()
	a.pediu_salto = true
	var pico := 0.0
	for i in 240:
		a._physics_process(DT)
		pico = maxf(pico, a._pos_atual.y)
	verificar_perto(pico, a.atleta.impulsao, 0.02, "altura máxima do salto = impulsão")
	a.free()


func test_aceleracao_humana_sem_teleporte() -> void:
	var a := _novo_atleta()
	a.entrada_mover = Vector2(0, -1)  # para frente
	var tempo_ate_max := -1.0
	for i in 600:
		a._physics_process(DT)
		if tempo_ate_max < 0.0 and a.rapidez_horizontal() >= a.atleta.vel_max_frente - 0.01:
			tempo_ate_max = (i + 1) * DT
	var esperado := a.atleta.vel_max_frente / a.atleta.aceleracao
	verificar_perto(tempo_ate_max, esperado, 0.05, "tempo até a velocidade máxima = v/a")
	verificar(a._pos_atual.z < 0.0 or a._pos_atual.z == a.limite_z_min, "andou para frente (-Z)")
	a.free()


func test_nao_muda_direcao_no_ar() -> void:
	var a := _novo_atleta()
	a.pediu_salto = true
	a._physics_process(DT)
	a.entrada_mover = Vector2(1, 0)
	for i in 20:
		a._physics_process(DT)
	verificar_perto(a.velocidade.x, 0.0, 0.001, "sem controle lateral durante o salto")
	a.free()
