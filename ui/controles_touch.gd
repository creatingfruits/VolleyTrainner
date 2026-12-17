## Controles de toque com vários dedos ao mesmo tempo:
## - metade do joystick (esquerda, ou direita no modo canhoto): joystick flutuante para andar;
## - outra metade: arrastar para olhar;
## - botões redondos de ação.
## Teclado/mouse funcionam só para depuração (WASD, espaço, E, Q).
class_name ControlesTouch
extends Control

signal botao_apertado(id: StringName)

const COR_ARO := Color(0.85, 0.88, 1.0)
const COR_OURO := Color("d9b45a")

var controles: ConfigControles
## Saída lida pelo jogo a cada quadro.
var vetor_mover := Vector2.ZERO
var olhar_acumulado := Vector2.ZERO

## id -> {pos: Vector2 (relativa ao canto), raio, rotulo}
var _botoes := {}
var _dedo_joystick := -1
var _centro_joystick := Vector2.ZERO
var _ponta_joystick := Vector2.ZERO
var _dedo_olhar := -1
## dedo -> id do botão segurado
var _dedos_botao := {}
var _fonte: Font


func _init(config: ConfigControles) -> void:
	controles = config
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_fonte = ThemeDB.fallback_font


## Adiciona um botão. 'canto' é a distância (em px) do canto inferior do lado dos botões.
func adicionar_botao(id: StringName, rotulo: String, canto: Vector2, raio := 62.0) -> void:
	_botoes[id] = {"canto": canto, "raio": raio, "rotulo": rotulo}
	queue_redraw()


func renomear_botao(id: StringName, rotulo: String) -> void:
	if _botoes.has(id):
		_botoes[id]["rotulo"] = rotulo
		queue_redraw()


## Lê e zera o giro acumulado desde o último quadro.
func consumir_olhar() -> Vector2:
	var o := olhar_acumulado
	olhar_acumulado = Vector2.ZERO
	return o


func _centro_botao(b: Dictionary) -> Vector2:
	var c: Vector2 = b["canto"] * controles.tamanho_botoes
	var y := size.y - c.y
	return Vector2(c.x if controles.canhoto else size.x - c.x, y)


func _raio_botao(b: Dictionary) -> float:
	return b["raio"] * controles.tamanho_botoes


func _lado_joystick(p: Vector2) -> bool:
	var esquerda := p.x < size.x * 0.5
	return esquerda != controles.canhoto


func _gui_input(evento: InputEvent) -> void:
	if evento is InputEventScreenTouch:
		_tratar_toque(evento)
		accept_event()
	elif evento is InputEventScreenDrag:
		_tratar_arrasto(evento)
		accept_event()


func _tratar_toque(e: InputEventScreenTouch) -> void:
	if e.pressed:
		var id := _botao_em(e.position)
		if id != &"":
			_dedos_botao[e.index] = id
			botao_apertado.emit(id)
		elif _lado_joystick(e.position) and _dedo_joystick == -1:
			_dedo_joystick = e.index
			_centro_joystick = e.position
			_ponta_joystick = e.position
		elif _dedo_olhar == -1:
			_dedo_olhar = e.index
	else:
		_dedos_botao.erase(e.index)
		if e.index == _dedo_joystick:
			_dedo_joystick = -1
			vetor_mover = Vector2.ZERO
		if e.index == _dedo_olhar:
			_dedo_olhar = -1
	queue_redraw()


func _tratar_arrasto(e: InputEventScreenDrag) -> void:
	if e.index == _dedo_joystick:
		var r := controles.raio_joystick * controles.tamanho_botoes
		var d := (e.position - _centro_joystick).limit_length(r)
		_ponta_joystick = _centro_joystick + d
		var v := d / r
		vetor_mover = Vector2.ZERO if v.length() < controles.zona_morta else v
		queue_redraw()
	elif e.index == _dedo_olhar:
		olhar_acumulado += e.relative


func _botao_em(p: Vector2) -> StringName:
	for id in _botoes:
		var b: Dictionary = _botoes[id]
		if p.distance_to(_centro_botao(b)) <= _raio_botao(b) * 1.15:
			return id
	return &""


func esta_segurando(id: StringName) -> bool:
	return id in _dedos_botao.values()


## Teclado para depuração no PC.
func _unhandled_key_input(evento: InputEvent) -> void:
	var k := evento as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_SPACE: botao_apertado.emit(&"saltar")
		KEY_E: botao_apertado.emit(&"lancar")
		KEY_Q: botao_apertado.emit(&"tipo")


func _process(_delta: float) -> void:
	if _dedo_joystick != -1:
		return
	var t := Vector2(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	vetor_mover = t.normalized()


func _draw() -> void:
	var a := controles.opacidade_botoes
	if _dedo_joystick != -1:
		var r := controles.raio_joystick * controles.tamanho_botoes
		draw_circle(_centro_joystick, r, Color(0.08, 0.1, 0.18, 0.35 * a))
		draw_arc(_centro_joystick, r, 0.0, TAU, 48, Color(COR_ARO, 0.6 * a), 3.0)
		draw_circle(_ponta_joystick, r * 0.4, Color(COR_ARO, 0.55 * a))
	for id in _botoes:
		var b: Dictionary = _botoes[id]
		var c := _centro_botao(b)
		var r := _raio_botao(b)
		var apertado := esta_segurando(id)
		draw_circle(c, r, Color(0.08, 0.11, 0.2, (0.75 if apertado else 0.45) * a))
		draw_arc(c, r, 0.0, TAU, 40, Color(COR_OURO, a), 3.0)
		var texto: String = b["rotulo"]
		var tam := int(18 * controles.tamanho_botoes)
		var largura := _fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		draw_string(_fonte, c + Vector2(-largura * 0.5, tam * 0.35), texto,
			HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(1, 1, 1, a))
