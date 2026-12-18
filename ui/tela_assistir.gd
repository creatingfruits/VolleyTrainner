## Interface do modo "Assistir": joystick (esquerda), arrastar para olhar, botões de subir/descer,
## câmeras predefinidas e SAIR. Reaproveita o ControlesTouch (toque com vários dedos; WASD no teclado).
## Teclado para testes: WASD anda, Q desce, E sobe, 1-6 vistas, Esc sai.
class_name TelaAssistir
extends Control

signal vista_pedida(vista: int)
signal sair

const COR_OURO := Color("d9b45a")
## (id do botão, texto, canto x, canto y, vista) — colunas de baixo para cima, a partir do canto inferior direito.
const BOTOES_VISTA := [
	[&"v_arquibancada", "ARQUIB.", 156.0, 60.0, CameraLivre.Vista.ARQUIBANCADA],
	[&"v_atras_a", "ATRÁS A", 156.0, 156.0, CameraLivre.Vista.ATRAS_A],
	[&"v_atras_b", "ATRÁS B", 156.0, 252.0, CameraLivre.Vista.ATRAS_B],
	[&"v_aerea", "AÉREA", 252.0, 60.0, CameraLivre.Vista.AEREA],
	[&"v_bola", "BOLA", 252.0, 156.0, CameraLivre.Vista.SEGUIR_BOLA],
	[&"v_atleta", "ATLETA", 252.0, 252.0, CameraLivre.Vista.SEGUIR_ATLETA],
]
const RAIO_VISTA := 44.0
const RAIO_VERTICAL := 44.0
const CANTO_SAIR := Vector2(56.0, 56.0)
const TECLAS_VISTA := {KEY_1: CameraLivre.Vista.ARQUIBANCADA, KEY_2: CameraLivre.Vista.ATRAS_A,
	KEY_3: CameraLivre.Vista.ATRAS_B, KEY_4: CameraLivre.Vista.AEREA, KEY_5: CameraLivre.Vista.SEGUIR_BOLA,
	KEY_6: CameraLivre.Vista.SEGUIR_ATLETA}

var controles: ControlesTouch
var vista_atual := -1
var _rotulo: Label


func _init(config: ConfigControles) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	controles = ControlesTouch.new(config)
	controles.mostrar_mira = false
	add_child(controles)
	controles.adicionar_botao(&"sobe", "SOBE", Vector2(60, 156), RAIO_VERTICAL)
	controles.adicionar_botao(&"desce", "DESCE", Vector2(60, 60), RAIO_VERTICAL)
	for b in BOTOES_VISTA:
		controles.adicionar_botao(b[0], b[1], Vector2(b[2], b[3]), RAIO_VISTA)
	controles.botao_apertado.connect(_ao_botao)
	_rotulo = Label.new()
	_rotulo.add_theme_font_size_override("font_size", 20)
	_rotulo.add_theme_color_override("font_color", COR_OURO)
	_rotulo.add_theme_color_override("font_outline_color", Color("0d1222"))
	_rotulo.add_theme_constant_override("outline_size", 6)
	_rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rotulo.position = Vector2(16, 12)
	add_child(_rotulo)
	resized.connect(_posicionar_sair)
	_posicionar_sair.call_deferred()


## O SAIR fica no canto superior direito (depende da altura da tela).
func _posicionar_sair() -> void:
	controles.adicionar_botao(&"sair", "SAIR", Vector2(CANTO_SAIR.x, size.y - CANTO_SAIR.y), 40.0)


func _ao_botao(id: StringName) -> void:
	if id == &"sair":
		sair.emit()
		return
	for b in BOTOES_VISTA:
		if b[0] == id:
			vista_pedida.emit(b[4])
			return


## Mostra o nome da vista e destaca o botão dela.
func mostrar_vista(v: int, nome: String) -> void:
	vista_atual = v
	_rotulo.text = "ASSISTINDO · " + nome
	controles.destaque = &""
	for b in BOTOES_VISTA:
		if b[4] == v:
			controles.destaque = b[0]


## Subir/descer: -1 a 1 (botões da tela ou Q/E).
func vertical() -> float:
	var v := 0.0
	if controles.esta_segurando(&"sobe") or Input.is_key_pressed(KEY_E):
		v += 1.0
	if controles.esta_segurando(&"desce") or Input.is_key_pressed(KEY_Q):
		v -= 1.0
	return v


func _unhandled_key_input(evento: InputEvent) -> void:
	var k := evento as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if TECLAS_VISTA.has(k.keycode):
		vista_pedida.emit(TECLAS_VISTA[k.keycode])
	elif k.keycode == KEY_ESCAPE:
		sair.emit()
