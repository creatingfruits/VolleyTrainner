## Tira screenshots das cenas principais (usado no GitHub Actions com xvfb).
## Uso: godot --path . --rendering-driver opengl3 -s res://tools/capturar.gd -- <pasta_saida>
extends SceneTree

const QUADROS_DE_ESPERA := 30
## Momentos da partida (tempo do jogo, s) e câmera: "1p" = visão do jogador, "cima" = vista geral.
const MOMENTOS := [[1.2, "1p", "02_partida_inicio"], [3.6, "1p", "03_saque"],
	[5.0, "cima", "04_rally_cima"], [6.2, "1p", "05_rally"], [8.0, "cima", "06_rally_cima"],
	[11.0, "1p", "07_mais_tarde"]]


func _initialize() -> void:
	_capturar_todas.call_deferred()


func _capturar_todas() -> void:
	var args := OS.get_cmdline_user_args()
	var saida: String = args[0] if args.size() > 0 else "user://screenshots"
	DirAccess.make_dir_recursive_absolute(saida)
	# Marca o "Como jogar" como já visto para o print mostrar o menu (a tela tem print próprio).
	var cfg := ConfigFile.new()
	cfg.load("user://config.cfg")
	cfg.set_value("tutorial", "como_jogar_visto", true)
	cfg.save("user://config.cfg")
	await _foto_cena("res://scenes/main.tscn", saida + "/01_menu.png")
	await _fotos_partida(saida)
	await _fotos_assistir(saida)
	quit(0)


func _foto_cena(caminho: String, arquivo: String) -> void:
	var cena: Node = load(caminho).instantiate()
	root.add_child(cena)
	for i in QUADROS_DE_ESPERA:
		await process_frame
	_salvar(arquivo)
	cena.queue_free()
	await process_frame


func _fotos_partida(saida: String) -> void:
	Engine.max_physics_steps_per_frame = 24  # no xvfb o fps é baixo: a física não pode atrasar
	var cena: Node = load("res://scenes/jogo.tscn").instantiate()
	root.add_child(cena)
	var modo: Modo4x4 = cena.modo
	var camera_cima := Node3D.new()
	cena.pipeline.raiz_mundo().add_child(camera_cima)
	camera_cima.position = Vector3(11, 9, 9)
	camera_cima.look_at(Vector3(0, 0, 0))
	for m in MOMENTOS:
		var limite := 5000
		while modo.tempo < m[0] and limite > 0:
			limite -= 1
			await process_frame
		if m[1] == "cima":
			cena.pipeline.seguir(camera_cima, 60.0)
		else:
			cena.pipeline.seguir(cena.jogador.olhos, 75.0)
		await process_frame
		await process_frame
		_salvar("%s/%s.png" % [saida, m[2]])
	# Pausa e configurações por cima da partida.
	cena.pipeline.seguir(cena.jogador.olhos, 75.0)
	cena.pausar()
	for i in 6:
		await process_frame
	_salvar(saida + "/14_pausa.png")
	cena._abrir_configuracoes()
	for i in 6:
		await process_frame
	_salvar(saida + "/15_configuracoes.png")
	cena._tela_config._mostrar_aba(2)
	for i in 6:
		await process_frame
	_salvar(saida + "/16_configuracoes_som.png")
	cena._tela_config._mostrar_aba(TelaConfiguracoes.ABA_ATLETA)
	for i in 6:
		await process_frame
	_salvar(saida + "/17_meu_atleta.png")
	cena._fechar_sobrepostas()
	cena._abrir_times(false)
	for i in 6:
		await process_frame
	_salvar(saida + "/18_times.png")
	cena._fechar_sobrepostas()
	cena.continuar()
	cena.queue_free()
	await process_frame


## Modo Assistir: uma foto de cada câmera predefinida (tempo do jogo, vista, nome do arquivo).
const MOMENTOS_ASSISTIR := [[1.5, CameraLivre.Vista.ARQUIBANCADA, "08_assistir_arquibancada"],
	[4.0, CameraLivre.Vista.ATRAS_A, "09_assistir_atras_a"], [6.0, CameraLivre.Vista.AEREA, "10_assistir_aerea"],
	[8.0, CameraLivre.Vista.SEGUIR_BOLA, "11_assistir_bola"],
	[10.0, CameraLivre.Vista.SEGUIR_ATLETA, "12_assistir_atleta"],
	[12.0, CameraLivre.Vista.ATRAS_B, "13_assistir_atras_b"]]


func _fotos_assistir(saida: String) -> void:
	Engine.max_physics_steps_per_frame = 24
	Sessao.modo_assistir = true
	Sessao.autojogo = true
	var cena: Node = load("res://scenes/assistir.tscn").instantiate()
	root.add_child(cena)
	var modo: Modo4x4 = cena.modo
	for m in MOMENTOS_ASSISTIR:
		var limite := 5000
		while modo.tempo < m[0] and limite > 0:
			limite -= 1
			await process_frame
		cena.camera.ir_para(m[1])
		cena.tela.mostrar_vista(cena.camera.vista, cena.camera.nome_vista())
		for i in 40:  # a câmera desliza até a vista nova
			await process_frame
		_salvar("%s/%s.png" % [saida, m[2]])
	cena.queue_free()
	Sessao.modo_assistir = false
	Sessao.autojogo = false
	await process_frame


func _salvar(arquivo: String) -> void:
	root.get_texture().get_image().save_png(arquivo)
	print("screenshot: ", arquivo)
