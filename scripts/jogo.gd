## Cena do jogo: monta renderização pixelada, cenário, o atleta do jogador em
## 1ª pessoa, a bola e o Modo 4x4; liga os controles touch e o placar.
extends Node

const COR_OURO := Color("d9b45a")
const COR_FUNDO := Color("141b2e")

@export var quadra: ConfigQuadra = preload("res://data/quadra_oficial.tres")
@export var config_bola: ConfigBola = preload("res://data/bola_oficial.tres")
@export var atleta_cfg: ConfigAtleta = preload("res://data/atleta_jogador.tres")
@export var controles_cfg: ConfigControles = preload("res://data/controles_padrao.tres")
@export var grafico: ConfigGrafico = preload("res://data/grafico_padrao.tres")

var pipeline: PipelinePixel
var jogador: AtletaJogador
var bola: Bola
var modo: Modo4x4
var controles: ControlesTouch
var maos: MaosPrimeiraPessoa
var _rotulo_msg: Label
var _rotulo_placar: Label
var _rotulo_fps: Label
var _rotulo_chamada: Label3D
var _tempo_msg := 0.0
var _camada: CanvasLayer


func _ready() -> void:
	pipeline = PipelinePixel.new(grafico)
	add_child(pipeline)
	var mundo := pipeline.raiz_mundo()
	var cenario := ConstrutorCenario.new()
	cenario.quadra = quadra
	mundo.add_child(cenario)

	jogador = AtletaJogador.new()
	jogador.config = atleta_cfg
	jogador.controles = controles_cfg
	mundo.add_child(jogador)
	pipeline.seguir(jogador.olhos, controles_cfg.fov)
	maos = MaosPrimeiraPessoa.new()
	jogador.olhos.add_child(maos)
	maos.configurar(_aparencia_jogador(), atleta_cfg.altura)

	bola = Bola.new()
	bola.config_bola = config_bola
	bola.config_quadra = quadra
	mundo.add_child(bola)

	modo = Modo4x4.new()
	add_child(modo)
	modo.configurar(mundo, quadra, config_bola, jogador, bola)
	modo.conectar_sinais_bots()
	modo.mensagem.connect(_mostrar)
	modo.placar_mudou.connect(func(t): _rotulo_placar.text = t)
	modo.partida_acabou.connect(_mostrar_resumo)
	_criar_chamada(mundo)
	_criar_interface()
	_mostrar("Você é o %s — bom jogo!" % modo.nome_papel_jogador().to_lower(), 3.0)
	modo.iniciar()


func _aparencia_jogador() -> AparenciaAtleta:
	var ap := AparenciaAtleta.new()
	ap.cor_camiseta = Color("2c3a5e")
	ap.cor_pele = Color("c99a7c")
	return ap


func _criar_chamada(mundo: Node) -> void:
	_rotulo_chamada = Label3D.new()
	_rotulo_chamada.text = "MINHA!"
	_rotulo_chamada.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rotulo_chamada.font_size = 64
	_rotulo_chamada.pixel_size = 0.006
	_rotulo_chamada.modulate = COR_OURO
	_rotulo_chamada.outline_size = 12
	_rotulo_chamada.no_depth_test = true
	_rotulo_chamada.layers = 1 << (PipelinePixel.CAMADA_BOLA - 1)
	_rotulo_chamada.visible = false
	mundo.add_child(_rotulo_chamada)


func _criar_interface() -> void:
	_camada = CanvasLayer.new()
	add_child(_camada)
	controles = ControlesTouch.new(controles_cfg)
	_camada.add_child(controles)
	controles.adicionar_botao(&"saltar", "SALTAR", Vector2(105, 115), 72)
	controles.adicionar_botao(&"manchete", "MANCHETE", Vector2(270, 82), 54)
	controles.adicionar_botao(&"toque", "TOQUE", Vector2(250, 235), 52)
	controles.adicionar_botao(&"ataque", "ATAQUE", Vector2(105, 290), 56)
	controles.adicionar_botao(&"peixinho", "PEIXINHO", Vector2(420, 72), 46)
	controles.adicionar_botao(&"chamar", "MINHA!", Vector2(400, 200), 40)
	controles.botao_apertado.connect(_ao_apertar)
	controles.botao_solto.connect(_ao_soltar)

	var painel := PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(COR_FUNDO, 0.82)
	estilo.border_color = COR_OURO
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(8)
	estilo.set_content_margin_all(8)
	painel.add_theme_stylebox_override("panel", estilo)
	painel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	painel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	painel.position.y = 8
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rotulo_placar = _rotulo(20, Color(0.92, 0.94, 1.0))
	painel.add_child(_rotulo_placar)
	_camada.add_child(painel)

	_rotulo_msg = _rotulo(26, COR_OURO)
	_rotulo_msg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_rotulo_msg.position.y = 70
	_camada.add_child(_rotulo_msg)
	_rotulo_fps = _rotulo(16, Color(0.8, 0.85, 1.0))
	_rotulo_fps.position = Vector2(12, 10)
	_rotulo_fps.visible = grafico.mostrar_fps or OS.is_debug_build()
	_camada.add_child(_rotulo_fps)


func _rotulo(tam: int, cor: Color) -> Label:
	var r := Label.new()
	r.add_theme_font_size_override("font_size", tam)
	r.add_theme_color_override("font_color", cor)
	r.add_theme_color_override("font_outline_color", Color("0d1222"))
	r.add_theme_constant_override("outline_size", 6)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.grow_horizontal = Control.GROW_DIRECTION_BOTH
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _ao_apertar(id: StringName) -> void:
	match id:
		&"saltar": jogador.segurando_salto = true
		&"manchete": jogador.iniciar_acao(Atleta.Acao.MANCHETE)
		&"toque": jogador.iniciar_acao(Atleta.Acao.TOQUE)
		&"ataque":
			if _jogador_sacando():
				modo.jogador_sacar()
			elif not jogador.no_chao():
				jogador.iniciar_acao(Atleta.Acao.ATAQUE if not _perto_rede_parado() else Atleta.Acao.BLOQUEIO)
		&"peixinho": jogador.iniciar_acao(Atleta.Acao.PEIXINHO)
		&"chamar":
			modo.contexto.chamada = jogador
			_mostrar("MINHA!", 0.8)


func _ao_soltar(id: StringName) -> void:
	if id == &"saltar":
		jogador.segurando_salto = false


func _jogador_sacando() -> bool:
	return modo.contexto.fase == ContextoJogo.Fase.SAQUE and modo.contexto.sacador == jogador


## No ar perto da rede sem ter corrido = bloqueio (as mãos sobem).
func _perto_rede_parado() -> bool:
	return absf(jogador.posicao_fisica().z) < 1.3 and not jogador.salto_com_passada


func _mostrar(texto: String, duracao := 2.5) -> void:
	_rotulo_msg.text = texto
	_tempo_msg = duracao


func _process(delta: float) -> void:
	jogador.entrada_mover = controles.vetor_mover
	jogador.olhar(controles.consumir_olhar())
	maos.aplicar_pose(jogador.pose, delta)
	controles.carga_salto = jogador.carga if jogador.estado == Atleta.Estado.CARREGANDO else -1.0
	controles.renomear_botao(&"ataque", "SACAR" if _jogador_sacando() else
		("BLOQUEIO" if not jogador.no_chao() and _perto_rede_parado() else "ATAQUE"))
	_atualizar_chamada()
	controles.destaque = _acao_sugerida()
	_tempo_msg -= delta
	_rotulo_msg.modulate.a = clampf(_tempo_msg * 2.0, 0.0, 1.0)
	if _rotulo_fps.visible:
		_rotulo_fps.text = "%d fps" % Engine.get_frames_per_second()


## Mostra "MINHA!" em cima do bot que chamou a bola.
func _atualizar_chamada() -> void:
	var quem: Atleta = modo.contexto.chamada
	_rotulo_chamada.visible = quem != null and quem != jogador
	if _rotulo_chamada.visible:
		_rotulo_chamada.global_position = quem.position + Vector3(0, quem.config.altura + 0.45, 0)


## Sugere (com o botão pulsando) a ação quando a bola vai cair perto de você.
## Ajuda a aprender os botões; não joga por você.
func _acao_sugerida() -> StringName:
	var c := modo.contexto
	if _jogador_sacando():
		return &"ataque"
	if c.fase != ContextoJogo.Fase.BOLA_EM_JOGO or (c.chamada != null and c.chamada != jogador):
		return &""
	if not jogador.no_chao():
		return &"ataque"
	var queda := c.previsao_ponto
	if ContextoJogo.lado_do_ponto(queda) != jogador.lado:
		return &""
	var p := jogador.posicao_fisica()
	if Vector2(queda.x - p.x, queda.z - p.z).length() > 2.5:
		return &""
	if c.toques_lado == 1 and c.papel(jogador) == ContextoJogo.Papel.LEVANTADOR:
		return &"toque"
	if c.toques_lado == 2:
		return &"saltar"
	return &"manchete"


func _mostrar_resumo(r: Dictionary) -> void:
	var venceu: bool = r["vencedor"] == Modo4x4.LADO_JOGADOR
	var painel := PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(COR_FUNDO, 0.94)
	estilo.border_color = COR_OURO
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(12)
	estilo.set_content_margin_all(24)
	painel.add_theme_stylebox_override("panel", estilo)
	painel.set_anchors_preset(Control.PRESET_CENTER)
	painel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	painel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var col := VBoxContainer.new()
	painel.add_child(col)
	col.add_child(_rotulo(40, COR_OURO))
	col.get_child(0).text = "VITÓRIA!" if venceu else "Derrota"
	var t := _rotulo(20, Color.WHITE)
	t.text = "%s\n\n%s" % [r["placar"], _texto_stats(r)]
	col.add_child(t)
	var botao := Button.new()
	botao.text = "  MENU  "
	botao.add_theme_font_size_override("font_size", 28)
	botao.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	col.add_child(botao)
	_camada.add_child(painel)
	controles.visible = false


func _texto_stats(r: Dictionary) -> String:
	var meu: Dictionary = r.get(r["id_jogador"], {})
	if meu.is_empty():
		return "Você não tocou na bola nesta partida."
	var toques := 0
	for n in meu["toques"].values():
		toques += n
	var rec: Dictionary = meu["recepcoes"]
	return "Você: %d toques · %d pontos de ataque · %d aces · %d bloqueios · %d erros\nRecepção: A %d · B %d · C %d" % [
		toques, meu["pontos_ataque"], meu["aces"], meu["pontos_bloqueio"], meu["erros"],
		rec["A"], rec["B"], rec["C"]]
