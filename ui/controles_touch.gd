## Controles de toque com vários dedos ao mesmo tempo:
## - metade do joystick (esquerda, ou direita no modo canhoto): joystick flutuante para andar;
## - outra metade: arrastar para olhar;
## - botões redondos de ação.
## Teclado/mouse funcionam só para depuração (WASD, espaço, E, Q).
class_name ControlesTouch
extends Control

signal botao_apertado(id: StringName)
signal botao_solto(id: StringName)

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
## Carga do salto (0–1) desenhada como anel no botão SALTAR; <0 esconde.
var carga_salto := -1.0
var mostrar_mira := true
## Botão em destaque (pulsando): ação sugerida agora.
var destaque: StringName = &""


func _init(config: ConfigControles) -> void:
	controles = config
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_fonte = ThemeDB.fallback_font


## Adiciona um botão. 'canto' é a distância (em px) do canto inferior do lado dos botões.
func adicionar_botao(id: StringName, rotulo: String, canto: Vector2, raio := 62.0) -> void:
	_botoes[id] = {"canto": canto, "raio": raio, "rotulo": rotulo, "visivel": true}
	queue_redraw()


func definir_visivel(id: StringName, visivel: bool) -> void:
	if _botoes.has(id) and _botoes[id]["visivel"] != visivel:
		_botoes[id]["visivel"] = visivel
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
		if _dedos_botao.has(e.index):
			botao_solto.emit(_dedos_botao[e.index])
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
		if not b["visivel"]:
			continue
		if p.distance_to(_centro_botao(b)) <= _raio_botao(b) * 1.15:
			return id
	return &""


## Solta todos os dedos (ao pausar: os toques soltos com o jogo parado se perderiam).
func soltar_tudo() -> void:
	for dedo in _dedos_botao.keys():
		botao_solto.emit(_dedos_botao[dedo])
	_dedos_botao.clear()
	for id in _teclas_seguradas.keys():
		botao_solto.emit(id)
	_teclas_seguradas.clear()
	_dedo_joystick = -1
	_dedo_olhar = -1
	vetor_mover = Vector2.ZERO
	olhar_acumulado = Vector2.ZERO
	queue_redraw()


func esta_segurando(id: StringName) -> bool:
	return id in _dedos_botao.values() or _teclas_seguradas.has(id)


## Teclado para depuração no PC.
const TECLAS := {KEY_SPACE: &"saltar", KEY_J: &"manchete", KEY_K: &"toque", KEY_L: &"ataque",
	KEY_SHIFT: &"peixinho", KEY_C: &"chamar", KEY_E: &"lancar", KEY_Q: &"tipo"}
var _teclas_seguradas := {}


func _unhandled_key_input(evento: InputEvent) -> void:
	var k := evento as InputEventKey
	if k == null or k.echo or not TECLAS.has(k.keycode):
		return
	var id: StringName = TECLAS[k.keycode]
	if k.pressed:
		_teclas_seguradas[id] = true
		botao_apertado.emit(id)
	else:
		_teclas_seguradas.erase(id)
		botao_solto.emit(id)


func _process(_delta: float) -> void:
	if not destaque.is_empty() or carga_salto >= 0.0:
		queue_redraw()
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
	if mostrar_mira:
		var m := size * 0.5
		var cor_mira := Color(1, 1, 1, 0.55)
		draw_line(m - Vector2(9, 0), m - Vector2(3, 0), cor_mira, 2.0)
		draw_line(m + Vector2(3, 0), m + Vector2(9, 0), cor_mira, 2.0)
		draw_line(m - Vector2(0, 9), m - Vector2(0, 3), cor_mira, 2.0)
		draw_line(m + Vector2(0, 3), m + Vector2(0, 9), cor_mira, 2.0)
	for id in _botoes:
		var b: Dictionary = _botoes[id]
		if not b["visivel"]:
			continue
		var c := _centro_botao(b)
		var r := _raio_botao(b)
		var apertado := esta_segurando(id)
		draw_circle(c, r, Color(0.08, 0.11, 0.2, (0.75 if apertado else 0.45) * a))
		var aro := 3.0
		if id == destaque:
			aro = 3.0 + 2.5 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012))
		draw_arc(c, r, 0.0, TAU, 40, Color(COR_OURO, a), aro)
		if id == &"acao" and carga_salto >= 0.0:
			draw_arc(c, r + 7.0, -PI * 0.5, -PI * 0.5 + TAU * carga_salto, 40, Color(1, 1, 1, 0.9), 6.0)
		var texto: String = b["rotulo"]
		var tam := int(18 * controles.tamanho_botoes)
		var largura := _fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		draw_string(_fonte, c + Vector2(-largura * 0.5, tam * 0.35), texto,
			HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(1, 1, 1, a))
