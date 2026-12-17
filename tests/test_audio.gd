## Testes do sistema de som (SomJogo + arquivos gerados por tools/gerar_sons.py).
extends CasoTeste


func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _novo_som() -> SomJogo:
	var s := SomJogo.new()
	_arvore().root.add_child(s)
	return s


func test_todos_eventos_tem_som() -> void:
	var s := _novo_som()
	for ev in SomJogo.EVENTOS:
		verificar(s.quantidade_variacoes(ev) >= 1, "evento sem arquivo: %s" % ev)
	verificar(s.quantidade_variacoes(SomJogo.PASSOS) >= 4, "passos precisa de 4 variações")
	s.free()


func test_tocar_nao_quebra_e_pool_nao_cresce() -> void:
	var s := _novo_som()
	var antes := s.tamanho_pool()
	verificar(antes > 0, "pool vazio")
	var no_ouvinte := Node3D.new()
	_arvore().root.add_child(no_ouvinte)
	s.definir_ouvinte(no_ouvinte)
	for i in 100:
		var ev: StringName = SomJogo.EVENTOS[i % SomJogo.EVENTOS.size()]
		if ev == SomJogo.AMBIENTE:
			continue
		s.tocar(ev, Vector3(i % 9, 1.0, -i % 7), randf())
		s.tocar_2d(SomJogo.INTERFACE_CLIQUE)
	verificar_igual(s.tamanho_pool(), antes, "pool cresceu")
	verificar(s.tocar(&"nao_existe", Vector3.ZERO) == null, "evento inexistente deveria devolver null")
	s.iniciar_ambiente()
	s.definir_volume_ambiente(0.5)
	s.parar_ambiente()
	s.free()
	no_ouvinte.free()


func test_reaproveita_tocadores() -> void:
	var s := _novo_som()
	var vistos := {}
	# Nos testes a árvore ainda não está ativa (tocar devolve null), então testamos a escolha direto.
	s.tamanho_pool()
	for i in 40:
		var p: AudioStreamPlayer3D = s._pegar_3d()
		vistos[p.get_instance_id()] = true
	verificar(vistos.size() <= s.tamanho_pool_3d, "usou mais tocadores que o pool")
	verificar_igual(vistos.size(), s.tamanho_pool_3d, "rodízio deveria passar por todos os tocadores")
	s.free()


func test_ambiente_em_laco() -> void:
	var st := load("res://assets/sons/ambiente_1.wav") as AudioStreamWAV
	verificar(st != null, "ambiente não carregou")
	if st == null:
		return
	var s := _novo_som()
	s.iniciar_ambiente()
	verificar(st.loop_mode != AudioStreamWAV.LOOP_DISABLED, "ambiente deveria tocar em laço")
	s.free()


func test_intensidade_e_volume() -> void:
	verificar_perto(SomJogo.intensidade_por_velocidade(0.0), 0.0, 0.001, "parada = 0")
	verificar_perto(SomJogo.intensidade_por_velocidade(25.0), 1.0, 0.001, "25 m/s = 1")
	verificar_perto(SomJogo.intensidade_por_velocidade(100.0), 1.0, 0.001, "limite em 1")
	verificar(SomJogo.intensidade_por_velocidade(5.0) < SomJogo.intensidade_por_velocidade(15.0), "cresce com a velocidade")
	var s := _novo_som()
	s.definir_volume_efeitos(2.0)
	verificar_perto(s.volume(SomJogo.EFEITOS), 1.0, 0.001, "volume limitado a 1")
	s.free()
