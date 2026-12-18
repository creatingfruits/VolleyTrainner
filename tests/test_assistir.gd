## Testes do modo "Assistir": câmera livre (vistas, limites, seguir atleta) e os parâmetros novos.
extends CasoTeste


func _camera() -> CameraLivre:
	return CameraLivre.new(load("res://data/config_camera_livre.tres"), load("res://data/quadra_oficial.tres"))


func test_vistas_predefinidas_levam_a_camera_ao_lugar() -> void:
	var c := _camera()
	c.ir_para(CameraLivre.Vista.AEREA)
	c._process(5.0)
	verificar(c.position.y > 15.0, "a vista aérea fica alta")
	verificar(c.pitch < -60.0, "a vista aérea olha para baixo")
	c.ir_para(CameraLivre.Vista.ATRAS_A)
	c._process(5.0)
	verificar(c.position.z > 9.0, "atrás do time A fica além da linha de fundo (+Z)")
	c.ir_para(CameraLivre.Vista.ATRAS_B)
	c._process(5.0)
	verificar(c.position.z < -9.0, "atrás do time B fica além da linha de fundo (-Z)")
	c.free()


func test_arquibancada_alterna_o_lado() -> void:
	var c := _camera()
	c.ir_para(CameraLivre.Vista.ARQUIBANCADA)
	c._process(5.0)
	var x1 := c.position.x
	c.ir_para(CameraLivre.Vista.ARQUIBANCADA)
	c._process(5.0)
	verificar(x1 * c.position.x < 0.0, "tocar de novo na arquibancada troca de lado")
	c.free()


func test_mover_respeita_limites_e_sai_da_vista_fixa() -> void:
	var c := _camera()
	c.ir_para(CameraLivre.Vista.ATRAS_A)
	c.mover(Vector2(1, 0), 1.0, 1000.0)
	c._process(5.0)
	verificar_igual(c.vista, CameraLivre.Vista.LIVRE, "mexer sai da vista fixa")
	verificar(c.position.x <= c.cfg.limite_horizontal.x + 0.01, "limite lateral")
	verificar(c.position.y <= c.cfg.altura_max + 0.01, "limite de altura")
	c.mover(Vector2.ZERO, -1.0, 1000.0)
	c._process(5.0)
	verificar(c.position.y >= c.cfg.altura_min - 0.01, "não entra no chão")
	c.free()


func test_olhar_limita_o_pitch_e_a_bola_mantem_o_seguir() -> void:
	var c := _camera()
	c.olhar(Vector2(0, -100000))
	verificar(c._pitch_alvo <= c.cfg.pitch_max + 0.01, "pitch limitado")
	c.vista = CameraLivre.Vista.SEGUIR_BOLA
	c.mover(Vector2(0, 1), 0.0, 0.1)
	verificar_igual(c.vista, CameraLivre.Vista.SEGUIR_BOLA, "andar não tira do seguir bola")
	c.free()


func test_seguir_atleta_passa_para_o_proximo() -> void:
	var c := _camera()
	for i in 3:
		var a := Atleta.new()
		a.config = ConfigAtleta.new()
		a._ready()
		c.atletas.append(a)
	c.ir_para(CameraLivre.Vista.SEGUIR_ATLETA)
	verificar_igual(c.indice_atleta, 0, "começa no primeiro")
	c.ir_para(CameraLivre.Vista.SEGUIR_ATLETA)
	verificar_igual(c.indice_atleta, 1, "tocar de novo vai para o próximo")
	c._process(1.0)
	c.olhar(Vector2(10, 0))
	verificar_igual(c.vista, CameraLivre.Vista.LIVRE, "arrastar o dedo solta o atleta")
	for a in c.atletas:
		a.free()
	c.free()


func test_parametros_de_efeitos_carregam() -> void:
	var e: ConfigEfeitos = load("res://data/config_efeitos.tres")
	verificar(e != null and e.puffs_max > 0, "ConfigEfeitos carrega")
	verificar(e.rede_divisoes.x > 0 and e.rede_divisoes.y > 0, "rede subdividida")
	verificar(not Sessao.modo_assistir, "assistir começa desligado")
