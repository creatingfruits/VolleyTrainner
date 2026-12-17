## Cena do jogo (Etapa 1: Treino Livre). Monta tudo por código:
## renderização pixelada, cenário, atleta em 1ª pessoa, bola, sacador e controles.
extends Node

const COR_OURO := Color("d9b45a")
const COR_PAINEL := Color(0.07, 0.09, 0.16, 0.7)

@export var quadra: ConfigQuadra = preload("res://data/quadra_oficial.tres")
@export var config_bola: ConfigBola = preload("res://data/bola_oficial.tres")
@export var atleta_cfg: ConfigAtleta = preload("res://data/atleta_jogador.tres")
@export var controles_cfg: ConfigControles = preload("res://data/controles_padrao.tres")
@export var grafico: ConfigGrafico = preload("res://data/grafico_padrao.tres")
@export var lancamentos: ConfigLancamentos = preload("res://data/lancamentos_teste.tres")

var pipeline: PipelinePixel
var atleta: AtletaJogador
var bola: Bola
var treino: TreinoLivre
var controles: ControlesTouch
var _rotulo_msg: Label
var _rotulo_fps: Label
var _tempo_msg := 0.0


func _ready() -> void:
	pipeline = PipelinePixel.new(grafico)
	add_child(pipeline)
	var mundo := pipeline.raiz_mundo()

	var cenario := ConstrutorCenario.new()
	cenario.quadra = quadra
	mundo.add_child(cenario)

	atleta = AtletaJogador.new()
	atleta.atleta = atleta_cfg
	atleta.controles = controles_cfg
	atleta.position = Vector3(1.5, 0.0, 7.0)
	mundo.add_child(atleta)
	pipeline.seguir(atleta.olhos, controles_cfg.fov)

	bola = Bola.new()
	bola.config_bola = config_bola
	bola.config_quadra = quadra
	mundo.add_child(bola)

	var sacador := CorpoBoneco.new()
	sacador.atleta = ConfigAtleta.new()
	sacador.cor_camiseta = Color("a7adbd")
	sacador.cor_short = Color("5b6274")
	sacador.position = Vector3(0, 0, -quadra.meio_comprimento() - 1.4)
	mundo.add_child(sacador)
	sacador.criar_oclusores()

	treino = TreinoLivre.new(lancamentos, quadra, bola, sacador)
	add_child(treino)
	treino.mensagem.connect(_mostrar)
	_criar_interface()
	_mostrar("Treino livre: toque em LANÇAR")


func _criar_interface() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	controles = ControlesTouch.new(controles_cfg)
	camada.add_child(controles)
	controles.adicionar_botao(&"saltar", "SALTAR", Vector2(110, 120), 70)
	controles.adicionar_botao(&"lancar", "LANÇAR", Vector2(270, 90), 56)
	controles.adicionar_botao(&"tipo", "TIPO", Vector2(110, 290), 48)
	controles.botao_apertado.connect(_ao_apertar)

	_rotulo_msg = _rotulo(26, COR_OURO)
	_rotulo_msg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_rotulo_msg.position.y = 24
	camada.add_child(_rotulo_msg)
	_rotulo_fps = _rotulo(16, Color(0.8, 0.85, 1.0))
	_rotulo_fps.position = Vector2(12, 10)
	_rotulo_fps.visible = grafico.mostrar_fps or OS.is_debug_build()
	camada.add_child(_rotulo_fps)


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
		&"saltar": atleta.pediu_salto = true
		&"lancar": treino.pedir_lancamento()
		&"tipo": _mostrar("Tipo: " + treino.proximo_tipo())


func _mostrar(texto: String) -> void:
	_rotulo_msg.text = texto
	_tempo_msg = 3.0


func _process(delta: float) -> void:
	atleta.entrada_mover = controles.vetor_mover
	atleta.olhar(controles.consumir_olhar())
	_tempo_msg -= delta
	_rotulo_msg.modulate.a = clampf(_tempo_msg, 0.0, 1.0)
	if _rotulo_fps.visible:
		_rotulo_fps.text = "%d fps" % Engine.get_frames_per_second()
