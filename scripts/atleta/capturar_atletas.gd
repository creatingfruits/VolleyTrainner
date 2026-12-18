## Screenshots dos atletas (cena de teste) pelo pipeline pixelado real e em resolução cheia.
## Uso: godot --path . --rendering-driver opengl3 -s res://scripts/atleta/capturar_atletas.gd -- <pasta>
extends SceneTree

const CENA := "res://scenes/teste_atletas.tscn"
const QUADROS := 45
const E := Pose.Estado

var _pipeline: PipelinePixel
var _olhos: Node3D
var _cena: Node3D
var _saida := ""


func _initialize() -> void:
	_capturar.call_deferred()


func _capturar() -> void:
	var args := OS.get_cmdline_user_args()
	_saida = args[0] if args.size() > 0 else "user://atletas"
	DirAccess.make_dir_recursive_absolute(_saida)
	var grafico: ConfigGrafico = load("res://data/grafico_padrao.tres").duplicate()
	_pipeline = PipelinePixel.new(grafico)
	root.add_child(_pipeline)
	_cena = (load(CENA) as PackedScene).instantiate()
	_pipeline.raiz_mundo().add_child(_cena)
	_olhos = Node3D.new()
	_cena.add_child(_olhos)
	_pipeline.seguir(_olhos, 70.0)
	for c in _corpos():
		c.criar_oclusores()

	# 0) Retratos de perto (aparência, cabelos, rostos).
	var nomes0 := ["Azul1", "Azul2", "Azul3", "Cinza1", "Cinza2"]
	for i in 5:
		var c := _corpo(nomes0[i])
		c.position = Vector3(-1.6 + i * 0.8, 0, 2.0)
		c.rotation = Vector3(0, PI * (0.9 if i % 2 == 0 else 1.1), 0)
		c.previa_estado = E.PRONTO
		c.previa_olhar = Vector3(0, 1.5, 6.0)
	_camera(Vector3(0, 1.45, 5.3), Vector3(0, 1.05, 2.0))
	await _foto("0_retratos", grafico)
	_corpo("Azul1").position = Vector3(-1.0, 0.55, -0.5)
	_corpo("Azul2").position = Vector3(1.8, 0.7, -2.4)
	_corpo("Azul3").position = Vector3(-2.6, 0.0, -6.0)
	_corpo("Cinza1").position = Vector3(2.3, 0.0, 4.2)
	_corpo("Cinza2").position = Vector3(-2.2, 0.0, 3.2)
	for n in ["Azul1", "Azul2", "Azul3"]:
		_corpo(n).rotation = Vector3(0, PI, 0)
	for n in ["Cinza1", "Cinza2"]:
		_corpo(n).rotation = Vector3.ZERO
	_corpo("Azul1").previa_estado = E.SALTO_BLOQUEIO
	_corpo("Azul2").previa_estado = E.SALTO_ATAQUE
	_corpo("Azul3").previa_estado = E.MANCHETE
	_corpo("Cinza2").previa_estado = E.PEIXINHO
	for c in _corpos():
		c.previa_olhar = Vector3(0, 2.5, 0)

	# 1) Vista de jogo: do nosso fundo de quadra olhando a rede.
	var cinza2 := _corpo("Cinza2")
	cinza2.previa_progresso = 0.6
	var azul2 := _corpo("Azul2")
	azul2.previa_olhar = Vector3(1.0, 3.2, -1.0)
	_camera(Vector3(0.6, 1.7, 9.5), Vector3(0, 1.2, -1.5))
	await _foto("1_jogo", grafico)
	_camera(Vector3(-0.5, 1.75, 3.5), Vector3(0, 1.4, -2.5))
	await _foto("1b_jogo_perto", grafico)

	# 2) Fila de frente (alturas diferentes, poses de fundamento), no chão.
	var fila := [["Cinza1", E.PRONTO, 0.0], ["Azul3", E.MANCHETE, 0.0], ["Azul2", E.TOQUE, 0.0],
		["Azul1", E.SALTO_BLOQUEIO, 0.0], ["Cinza2", E.PEIXINHO, 0.5]]
	for i in fila.size():
		var c := _corpo(fila[i][0])
		c.position = Vector3(-2.6 + i * 1.3, 0, 2.0)
		c.rotation = Vector3(0, PI, 0)
		c.previa_estado = fila[i][1]
		c.previa_progresso = fila[i][2]
		c.previa_olhar = Vector3(0, 1.6, 7.0)
	_camera(Vector3(0, 1.25, 5.6), Vector3(0, 1.0, 2.0))
	await _foto("2_fila", grafico)

	# 3) Sequência de ataque vista de lado.
	var seq := [[E.PASSADA, 0.9, 0.0], [E.CARREGANDO_SALTO, 1.0, 0.0], [E.SALTO_ATAQUE, 0.0, 0.6],
		[E.BATIDA, 0.35, 0.6], [E.BATIDA, 0.85, 0.5]]
	var nomes := ["Azul2", "Azul1", "Azul3", "Cinza1", "Cinza2"]
	for i in seq.size():
		var c := _corpo(nomes[i])
		c.position = Vector3(-2.8 + i * 1.4, seq[i][2], 2.0)
		c.rotation = Vector3(0, -PI * 0.5, 0)  # olhando para +X
		c.previa_estado = seq[i][0]
		c.previa_progresso = seq[i][1]
		c.previa_velocidade = Vector3(0, 0, -3.5) if seq[i][0] == E.PASSADA else Vector3.ZERO
		c.previa_olhar = c.position + Vector3(2.0, 3.0, 0)
	_camera(Vector3(0, 1.3, 6.0), Vector3(0, 1.2, 2.0))
	await _foto("3_ataque_lado", grafico)

	# 4) Saques e comemoração, 3/4 de frente.
	var saq := [[E.SAQUE_LANCAMENTO, 0.6], [E.SAQUE_BATIDA, 0.3], [E.SAQUE_POR_BAIXO, 0.5],
		[E.LAMENTAR, 0.0], [E.COMEMORAR, 0.0]]
	for i in saq.size():
		var c := _corpo(nomes[i])
		c.position = Vector3(-2.8 + i * 1.4, 0, 2.0)
		c.rotation = Vector3(0, PI * 0.8, 0)
		c.previa_estado = saq[i][0]
		c.previa_progresso = saq[i][1]
		c.previa_velocidade = Vector3.ZERO
		c.previa_olhar = c.position + Vector3(0, 3.0, 2.0)
	_camera(Vector3(0.8, 1.3, 5.8), Vector3(0, 1.0, 2.0))
	await _foto("4_saques", grafico)

	# 5) Distância de jogo: rostos a ~8 m.
	for i in 5:
		var c := _corpo(nomes[i])
		c.position = Vector3(-3.0 + i * 1.5, 0, -2.0)
		c.rotation = Vector3(0, PI, 0)
		c.previa_estado = E.PRONTO
		c.previa_olhar = Vector3(0, 1.7, 7.0)
	_camera(Vector3(0, 1.7, 6.0), Vector3(0, 1.2, -2.0))
	await _foto("5_distancia_8m", grafico)

	# 5b) Reações: as variantes de comemoração (fila da frente) e de lamento.
	var reac := [[CorpoAtleta.Reacao.COMEMORAR, CorpoAtleta.Comemoracao.PULINHOS],
		[CorpoAtleta.Reacao.COMEMORAR, CorpoAtleta.Comemoracao.SOCO_NO_AR],
		[CorpoAtleta.Reacao.COMEMORAR, CorpoAtleta.Comemoracao.BRACOS_ABERTOS],
		[CorpoAtleta.Reacao.LAMENTAR, CorpoAtleta.Lamento.MAOS_NA_CABECA],
		[CorpoAtleta.Reacao.LAMENTAR, CorpoAtleta.Lamento.MAOS_NOS_JOELHOS]]
	for i in 5:
		var c := _corpo(nomes[i])
		c.position = Vector3(-2.8 + i * 1.4, 0, 2.0)
		c.rotation = Vector3(0, PI * 0.9, 0)
		c.previa_estado = E.PRONTO
		c.previa_olhar = Vector3(0, 1.6, 7.0)
		c.reagir(reac[i][0], 999.0)
		c._variante = reac[i][1]
	_camera(Vector3(0.3, 1.3, 6.2), Vector3(0, 1.0, 2.0))
	await _foto("5b_reacoes", grafico)
	for c in _corpos():
		c.limpar_reacao()

	# 5c) Movimento: passinho lateral, preparação de bloqueio perto da rede, manchete de lado, toque.
	var mov := [[E.DESLOCAMENTO, Vector3(2.5, 0, 0), Vector3(-2.6, 0, 2.0)],
		[E.DESLOCAMENTO, Vector3(-2.5, 0, 0), Vector3(-1.3, 0, 2.0)],
		[E.CARREGANDO_SALTO, Vector3.ZERO, Vector3(0.0, 0, 0.6)],
		[E.MANCHETE, Vector3.ZERO, Vector3(1.3, 0, 2.0)],
		[E.TOQUE, Vector3.ZERO, Vector3(2.6, 0, 2.0)]]
	for i in 5:
		var c := _corpo(nomes[i])
		c.position = mov[i][2]
		c.rotation = Vector3(0, PI, 0)
		c.previa_estado = mov[i][0]
		c.previa_progresso = 0.6
		c.previa_velocidade = mov[i][1]
		c.previa_olhar = Vector3(0, 1.6, 7.0)
		c.previa_usar_alvo = i == 3
		c.previa_alvo_maos = c.position + Vector3(0.5, 0.75, 0.45)
	_camera(Vector3(0, 1.4, 6.6), Vector3(0, 0.9, 1.6))
	await _foto("5c_movimento", grafico)
	for c in _corpos():
		c.previa_usar_alvo = false
		c.previa_velocidade = Vector3.ZERO

	# 6) 1ª pessoa: mãos do jogador.
	var ap: AparenciaAtleta = _corpo("Cinza1").aparencia
	var maos := MaosPrimeiraPessoa.new()
	_olhos.add_child(maos)
	maos.configurar(ap, 1.8)
	var pose := Pose.new()
	_camera(Vector3(1.5, 1.67, 7.0), Vector3(0.5, 1.6, -3.0))
	_pipeline.definir_fov(75.0)
	for est: Array in [[E.MANCHETE, "6_fp_manchete", 0.0], [E.TOQUE, "7_fp_toque", 0.0],
			[E.SALTO_BLOQUEIO, "8_fp_bloqueio", 0.0], [E.BATIDA, "9_fp_batida", 0.3], [E.PRONTO, "10_fp_pronto", 0.0]]:
		pose.estado = est[0]
		pose.progresso = est[2]
		for q in QUADROS:
			maos.aplicar_pose(pose, 1.0 / 60.0)
			await process_frame
		await _salvar(est[1])
	print("draw calls: ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" objetos: ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		" primitivas: ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit(0)


func _corpos() -> Array[CorpoAtleta]:
	var r: Array[CorpoAtleta] = []
	for f in _cena.get_children():
		if f is CorpoAtleta:
			r.append(f)
	return r


func _corpo(nome: String) -> CorpoAtleta:
	return _cena.get_node(nome) as CorpoAtleta


func _camera(de: Vector3, para: Vector3) -> void:
	_olhos.look_at_from_position(de, para)


## Foto pixelada (configuração do jogo) e outra em resolução cheia sem pós.
func _foto(nome: String, grafico: ConfigGrafico) -> void:
	for q in QUADROS:
		await process_frame
	await _salvar(nome)
	var fator := grafico.fator_resolucao
	grafico.fator_resolucao = 1
	_pipeline.aplicar_grafico()
	for q in 4:
		await process_frame
	await _salvar(nome + "_hd")
	grafico.fator_resolucao = fator
	_pipeline.aplicar_grafico()


func _salvar(nome: String) -> void:
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [_saida, nome])
	print("screenshot: ", nome)
