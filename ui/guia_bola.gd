## Guia da bola na tela (2D): um anel que nunca fica menor que um mínimo legível, a distância
## (m) da bola até a mão da ação do momento e, com a bola fora da tela (ou atrás), uma seta na
## borda apontando para onde ela está. Dourado = a bola já está ao alcance da mão.
class_name GuiaBola
extends Control

const COR_FORA := Color("f2f4fa")
const COR_ALCANCE := Color("d9b45a")
const COR_CONTORNO := Color(0.05, 0.07, 0.13, 0.75)
## Raio mínimo do anel (px de interface) e folga em volta da bola real.
const RAIO_MINIMO := 24.0
const FOLGA := 9.0
const LARGURA := 3.0
## Margem da borda da tela onde a seta fica (px) e tamanho da seta.
const MARGEM_SETA := 56.0
const TAMANHO_SETA := 28.0
## A distância só aparece até este valor (m).
const DIST_MAX_TEXTO := 9.0

var _ativo := false
var _pos := Vector2.ZERO
var _raio := RAIO_MINIMO
var _atras := false
var _alcance := false
var _dist := -1.0
var _fonte: Font


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fonte = ThemeDB.fallback_font
	visible = false


## `pos`/`raio_px` já em pixels de interface; `dist` < 0 = sem distância.
func atualizar(pos: Vector2, raio_px: float, atras: bool, alcance: bool, dist: float) -> void:
	_ativo = true
	_pos = pos
	_raio = maxf(raio_px + FOLGA, RAIO_MINIMO)
	_atras = atras
	_alcance = alcance
	_dist = dist
	visible = true
	queue_redraw()


func esconder() -> void:
	if _ativo:
		_ativo = false
		visible = false


## True se a bola (com a posição dada) aparece dentro da área útil da tela.
func na_tela() -> bool:
	return not _atras and _area().has_point(_pos)


func _area() -> Rect2:
	return Rect2(Vector2(MARGEM_SETA, MARGEM_SETA), size - Vector2(MARGEM_SETA, MARGEM_SETA) * 2.0)


func _draw() -> void:
	if not _ativo:
		return
	var cor := COR_ALCANCE if _alcance else COR_FORA
	if na_tela():
		draw_arc(_pos, _raio, 0.0, TAU, 40, COR_CONTORNO, LARGURA + 3.0)
		draw_arc(_pos, _raio, 0.0, TAU, 40, cor, LARGURA)
		if _dist >= 0.0 and _dist <= DIST_MAX_TEXTO:
			_texto("%.1f m" % _dist, _pos + Vector2(0, _raio + 22.0), cor)
		return
	# Fora da tela: seta na borda, na direção da bola (atrás da câmera inverte a direção).
	var centro := size * 0.5
	var dir := (_pos - centro) * (-1.0 if _atras else 1.0)
	if dir.length() < 1.0:
		dir = Vector2.DOWN
	dir = dir.normalized()
	var a := _area()
	var k := INF
	if absf(dir.x) > 0.001:
		k = minf(k, (a.size.x * 0.5) / absf(dir.x))
	if absf(dir.y) > 0.001:
		k = minf(k, (a.size.y * 0.5) / absf(dir.y))
	var ponta := centro + dir * k
	var normal := Vector2(-dir.y, dir.x)
	var tri := PackedVector2Array([ponta, ponta - dir * TAMANHO_SETA * 1.6 + normal * TAMANHO_SETA,
		ponta - dir * TAMANHO_SETA * 1.6 - normal * TAMANHO_SETA])
	draw_colored_polygon(tri, cor)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), COR_CONTORNO, 2.0)
	if _dist >= 0.0 and _dist <= DIST_MAX_TEXTO:
		_texto("%.1f m" % _dist, ponta - dir * (TAMANHO_SETA * 3.0), cor)


func _texto(t: String, centro: Vector2, cor: Color) -> void:
	var tam := 20
	var larg := _fonte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var origem := centro + Vector2(-larg * 0.5, tam * 0.35)
	draw_string_outline(_fonte, origem, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 5, COR_CONTORNO)
	draw_string(_fonte, origem, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)
