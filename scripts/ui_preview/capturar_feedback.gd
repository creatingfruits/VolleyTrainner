## Prévia dos componentes de feedback visual (anel de tempo, rastro, marcas de queda, popup de
## ponto, placar, anel/etiqueta de time, balões de fala, clarão e tremor) numa quadra pequena,
## vista em primeira pessoa com o pipeline pixelado de verdade. Tira algumas fotos.
## Uso: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##   -s res://scripts/ui_preview/capturar_feedback.gd -- <pasta>
extends SceneTree

const FOV := 75.0
const OLHOS := Vector3(1.2, 1.75, 6.8)
const OLHAR_PARA := Vector3(0.0, 1.1, -2.0)
const QUADROS_ESPERA := 12
const DT := 1.0 / 60.0
## Trajetória da cortada adversária (contato → chão do nosso lado) e onde a foto pega a bola.
const CORTADA_DE := Vector3(-3.2, 3.3, -0.6)
const CORTADA_ATE := Vector3(2.0, 0.15, 4.4)
const QUADROS_CORTADA := 26
const QUADRO_FOTO_CORTADA := 15
const RAIO_BOLA := 0.105
const VIDA_RASTRO_PREVIA := 0.6
const PONTO_BLOQUEIO := Vector3(3.9, 2.55, 0.3)
const ANEL_TOTAL := 0.9
const ANEL_FOTO_1 := 0.4
## Quadros entre mostrar o popup e a foto (para pegar o número já pulando).
const QUADROS_POPUP := 14
const QUADROS_ANIMACAO := 30
const QUADROS_EFEITO := 6
const QUADROS_CONFETE := 14

var _saida := ""
var _olhos: Node3D
var _bola: MeshInstance3D
var _rastro: RastroBola
var _anel_tempo: AnelTempo
var _popup: PopupPonto
var _placar: PlacarHud
var _flash: FlashImpacto
var _efeitos: EfeitosJogada
var _tremor := TremorCamera.new()
var _baloes: Array[BalaoFala] = []
var _marca_dentro: MarcaQueda
var _marca_fora: MarcaQueda


func _initialize() -> void:
	_capturar.call_deferred()


func _capturar() -> void:
	var args := OS.get_cmdline_user_args()
	_saida = args[0] if args.size() > 0 else "user://feedback"
	DirAccess.make_dir_recursive_absolute(_saida)
	var pipeline := PipelinePixel.new(load("res://data/grafico_padrao.tres"))
	root.add_child(pipeline)
	# A camada nítida é um viewport transparente: sem alfa pré-multiplicado na hora de juntar,
	# tudo que é semitransparente (rastro, anéis) fica escuro/"barrento". Simula aqui a correção
	# sugerida para o PipelinePixel (material PREMULT_ALPHA no container da bola).
	# Para ver como fica SEM a correção: variável de ambiente SEM_PREMUL=1.
	if OS.get_environment("SEM_PREMUL") != "1":
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		pipeline.viewport_bola.get_parent().material = m
	var mundo := pipeline.raiz_mundo()
	var cenario := ConstrutorCenario.new()
	cenario.quadra = load("res://data/quadra_oficial.tres")
	mundo.add_child(cenario)
	_olhos = Node3D.new()
	mundo.add_child(_olhos)
	_olhos.look_at_from_position(OLHOS, OLHAR_PARA)
	pipeline.seguir(_olhos, FOV)
	_criar_atletas(mundo)
	_criar_bola(mundo)
	_criar_feedback(mundo)
	var camada := CanvasLayer.new()
	root.add_child(camada)
	_placar = PlacarHud.new()
	camada.add_child(_placar)
	_popup = PopupPonto.new()
	camada.add_child(_popup)
	_placar.atualizar(12, 6, 1, 0, "SET POINT")
	await _esperar(QUADROS_ESPERA)

	# Foto 1: cortada adversária vindo (rastro coral), anel de tempo fechando, balões, marcas.
	_anel_tempo.mostrar(CORTADA_ATE, ANEL_TOTAL, ANEL_TOTAL)
	_baloes[0].falar("MINHA!", 3.0)
	_baloes[3].falar("VAI!", 3.0)
	_marca_dentro.marcar(Vector3(-2.6, 0, -5.2), true)
	_marca_fora.marcar(Vector3(5.0, 0, -6.0), false)
	_rastro.ativar(DesenhoChao.COR_CORAL)
	for q in QUADRO_FOTO_CORTADA:
		_bola.global_position = CORTADA_DE.lerp(CORTADA_ATE, float(q) / QUADROS_CORTADA)
		await process_frame
	# O xvfb roda a ~25 fps: fixa o estado do anel logo antes da foto (fora da janela, branco).
	_anel_tempo.mostrar(CORTADA_ATE, ANEL_FOTO_1, ANEL_TOTAL)
	await _salvar("1_cortada_anel")

	# Foto 2: anel dentro da janela (ouro) + popup do ponto (nosso) + clarão do bloqueio.
	_rastro.desativar()
	_placar.atualizar(13, 6, 1, 0, "SET POINT")
	_popup.mostrar(13, 6, true, "BLOQUEIO!", "Ponto do seu time · LEV na rede")
	_bola.global_position = PONTO_BLOQUEIO
	_tremor.adicionar(TremorCamera.TRAUMA_BLOQUEIO)
	await _esperar(QUADROS_POPUP)
	_anel_tempo.mostrar(CORTADA_ATE, 0.0, ANEL_TOTAL)
	_flash.disparar(_bola.global_position, 1.0)
	await _salvar("2_bloqueio_popup")

	# Foto 3: ponto do adversário (fora), sem rastro; marca coral bem visível.
	_flash.visible = false
	await _esperar(QUADROS_ANIMACAO)
	_marca_fora.marcar(Vector3(3.4, 0, 2.2), false)
	_placar.atualizar(13, 7, 1, 0, "")
	_popup.mostrar(13, 7, false, "FORA", "Seu ataque saiu pela lateral")
	_baloes[1].falar("FORA!", 3.0)
	await _esperar(QUADROS_ANIMACAO)
	await _salvar("3_fora_popup")

	# Foto 4: efeitos das jogadas (cortada forte, finta, bloqueio quebrado, recepção perfeita).
	_marca_fora.esconder()
	_popup.esconder()
	_efeitos.jogada(&"cortada_forte", Vector3(-2.2, 2.4, 0.8), 1.0, 1.0, false, true)
	_efeitos.jogada(&"finta", Vector3(0.6, 2.9, 0.2), 0.3, 1.0, true, true)
	_efeitos.jogada(&"bloqueio_quebrado", Vector3(2.6, 2.4, 0.4), 1.0, 1.0, true, true)
	_efeitos.jogada(&"recepcao", Vector3(-1.2, 0.9, 3.2), 1.0, 0.95, true, true)
	await _esperar(QUADROS_EFEITO)
	await _salvar("4_jogadas")

	# Foto 5: ponto nosso (confete na quadra de quem marcou).
	_efeitos.esconder_tudo()
	_efeitos.ponto(Vector3(0, 0, 4.5), true)
	await _esperar(QUADROS_CONFETE)
	await _salvar("5_confete")
	quit(0)


func _criar_atletas(mundo: Node) -> void:
	# [posição, nosso?, etiqueta]
	var lista := [
		[Vector3(-1.6, 0, 3.0), true, "LEV"], [Vector3(2.8, 0, 2.6), true, "PE"],
		[Vector3(-3.0, 0, 5.2), true, "LÍB"], [Vector3(-0.8, 0, -1.4), false, "PD"],
		[Vector3(1.8, 0, -3.6), false, "LEV"],
	]
	for item in lista:
		var cfg := ConfigAtleta.new()
		var ap := AparenciaAtleta.new()
		var nosso: bool = item[1]
		ap.cor_camiseta = Color("2c3a5e") if nosso else Color("b9bfcc")
		ap.cor_detalhe = DesenhoChao.COR_OURO if nosso else DesenhoChao.COR_CORAL
		var corpo := CorpoAtleta.new()
		corpo.atleta = cfg
		corpo.aparencia = ap
		corpo.previa = true
		mundo.add_child(corpo)
		corpo.position = item[0]
		corpo.look_at(Vector3(0, 0, 0) if nosso else Vector3(0, 0, 4), Vector3.UP, true)
		corpo.criar_oclusores()
		var anel := AnelTime.new()
		corpo.add_child(anel)
		anel.configurar(DesenhoChao.COR_OURO if nosso else DesenhoChao.COR_CORAL, item[2])
		var balao := BalaoFala.new()
		corpo.add_child(balao)
		_baloes.append(balao)


func _criar_bola(mundo: Node) -> void:
	var esfera := SphereMesh.new()
	esfera.radius = RAIO_BOLA
	esfera.height = RAIO_BOLA * 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("f0d65a")
	_bola = MeshInstance3D.new()
	_bola.mesh = esfera
	_bola.material_override = mat
	_bola.layers = DesenhoChao.camada_nitida()
	mundo.add_child(_bola)
	_bola.global_position = CORTADA_DE


func _criar_feedback(mundo: Node) -> void:
	_rastro = RastroBola.new()
	mundo.add_child(_rastro)
	_rastro.seguir(_bola)
	# O xvfb roda bem abaixo de 60 fps: rastro mais longo só na prévia, para ficar parecido com o jogo.
	_rastro.vida_ponto = VIDA_RASTRO_PREVIA
	_anel_tempo = AnelTempo.new()
	mundo.add_child(_anel_tempo)
	_marca_dentro = MarcaQueda.new()
	mundo.add_child(_marca_dentro)
	_marca_fora = MarcaQueda.new()
	mundo.add_child(_marca_fora)
	_flash = FlashImpacto.new()
	mundo.add_child(_flash)
	_efeitos = EfeitosJogada.new()
	mundo.add_child(_efeitos)


func _esperar(n: int) -> void:
	for i in n:
		await process_frame
		# Tremor aplicado nos olhos (como o jogo faria), com dt fixo para a foto ser repetível.
		_olhos.look_at_from_position(OLHOS + _tremor.deslocamento(DT), OLHAR_PARA)
		_olhos.rotation_degrees += _tremor.rotacao(DT)


func _salvar(nome: String) -> void:
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [_saida, nome])
	print("foto: ", nome)
