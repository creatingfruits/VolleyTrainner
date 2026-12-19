## Visual comum dos menus (paleta "hora azul": azul-noite com dourado). Cria botões, cartões,
## rótulos, chaves liga/desliga e barras deslizantes já estilizados, grandes para o dedo.
class_name TemaUI
extends RefCounted

const COR_FUNDO := Color("141b2e")
const COR_FUNDO_2 := Color("0d1222")
const COR_CARTAO := Color("1b2440")
const COR_BORDA := Color("2a3558")
const COR_OURO := Color("d9b45a")
const COR_OURO_CLARO := Color("f4dd8e")
const COR_TEXTO := Color("c9cfe0")
const COR_FRACO := Color("8c95b3")
const COR_BOTAO := Color(0.16, 0.2, 0.32)
const COR_BOTAO_HOVER := Color(0.22, 0.27, 0.42)
const COR_VERDE := Color("7fc79a")
const COR_VERMELHO := Color("d98b7a")
## Escurecimento atrás das telas que abrem por cima do jogo.
const COR_VEU := Color(0.03, 0.05, 0.1, 0.78)
const RAIO := 14
const MARGEM_BOTAO := 14
const SOMBRA := 6
const BORDA := 2
const ALTURA_MIN_BOTAO := 64.0


static func estilo(cor: Color, borda := Color.TRANSPARENT, raio := RAIO, sombra := 0) -> StyleBoxFlat:
	var e := StyleBoxFlat.new()
	e.bg_color = cor
	e.set_corner_radius_all(raio)
	e.set_content_margin_all(MARGEM_BOTAO)
	if borda.a > 0.0:
		e.border_color = borda
		e.set_border_width_all(BORDA)
	if sombra > 0:
		e.shadow_color = Color(0, 0, 0, 0.35)
		e.shadow_size = sombra
		e.shadow_offset = Vector2(0, sombra * 0.5)
	return e


## Botão grande. `primario` = dourado (ação principal); senão azul com borda.
static func botao(texto: String, tamanho := 26, primario := false) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size.y = ALTURA_MIN_BOTAO
	b.add_theme_font_size_override("font_size", tamanho)
	pintar(b, primario)
	return b


static func pintar(b: Button, ativo: bool) -> void:
	var base := COR_OURO if ativo else COR_BOTAO
	var hover := COR_OURO_CLARO if ativo else COR_BOTAO_HOVER
	b.add_theme_stylebox_override("normal", estilo(base, COR_BORDA if not ativo else Color.TRANSPARENT, RAIO, SOMBRA))
	b.add_theme_stylebox_override("hover", estilo(hover, Color.TRANSPARENT, RAIO, SOMBRA))
	b.add_theme_stylebox_override("pressed", estilo(base.darkened(0.2), Color.TRANSPARENT, RAIO, 0))
	b.add_theme_stylebox_override("focus", estilo(hover, COR_OURO_CLARO, RAIO, SOMBRA))
	b.add_theme_color_override("font_color", COR_FUNDO if ativo else COR_TEXTO)
	b.add_theme_color_override("font_hover_color", COR_FUNDO if ativo else Color.WHITE)
	b.add_theme_color_override("font_pressed_color", COR_FUNDO if ativo else Color.WHITE)
	b.add_theme_color_override("font_focus_color", COR_FUNDO if ativo else Color.WHITE)


static func rotulo(texto: String, tamanho := 22, cor := COR_TEXTO, centro := true) -> Label:
	var r := Label.new()
	r.text = texto
	if centro:
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_theme_font_size_override("font_size", tamanho)
	r.add_theme_color_override("font_color", cor)
	r.add_theme_color_override("font_outline_color", COR_FUNDO_2)
	r.add_theme_constant_override("outline_size", 4)
	return r


## Título grande com sombra dourada.
static func titulo(texto: String, tamanho := 64) -> Label:
	var r := rotulo(texto, tamanho, COR_OURO)
	r.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	r.add_theme_constant_override("shadow_offset_y", 4)
	r.add_theme_constant_override("outline_size", 8)
	return r


## Cartão (painel com borda) que segura um conteúdo com margem.
static func cartao(margem := 24) -> PanelContainer:
	var p := PanelContainer.new()
	var e := estilo(COR_CARTAO, COR_BORDA, RAIO + 4, 12)
	e.set_content_margin_all(margem)
	p.add_theme_stylebox_override("panel", e)
	return p


## Fundo que cobre a tela toda (degradê vertical azul-noite).
static func fundo_degrade() -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color("1d2a4a"))
	g.set_color(1, COR_FUNDO_2)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0.5, 0.0)
	t.fill_to = Vector2(0.5, 1.0)
	var r := TextureRect.new()
	r.texture = t
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func veu() -> ColorRect:
	var v := ColorRect.new()
	v.color = COR_VEU
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	return v


## Barra deslizante estilizada (trilho azul, parte cheia dourada, puxador grande).
static func barra(minimo: float, maximo: float, passo: float, valor: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = minimo
	s.max_value = maximo
	s.step = passo
	s.value = valor
	s.custom_minimum_size = Vector2(260, 44)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var trilho := estilo(COR_BOTAO, Color.TRANSPARENT, 8)
	trilho.set_content_margin_all(6)
	var cheio := estilo(COR_OURO, Color.TRANSPARENT, 8)
	cheio.set_content_margin_all(6)
	s.add_theme_stylebox_override("slider", trilho)
	s.add_theme_stylebox_override("grabber_area", cheio)
	s.add_theme_stylebox_override("grabber_area_highlight", cheio)
	s.add_theme_icon_override("grabber", _bolinha(COR_OURO_CLARO))
	s.add_theme_icon_override("grabber_highlight", _bolinha(Color.WHITE))
	return s


static var _cache_bolinha := {}


## Puxador redondo desenhado em código (sem arquivo de imagem).
static func _bolinha(cor: Color) -> ImageTexture:
	if _cache_bolinha.has(cor):
		return _cache_bolinha[cor]
	const TAM := 32
	var img := Image.create(TAM, TAM, false, Image.FORMAT_RGBA8)
	var c := Vector2(TAM, TAM) * 0.5
	for y in TAM:
		for x in TAM:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := clampf(TAM * 0.5 - d, 0.0, 1.0)
			var borda := d > TAM * 0.5 - 3.0
			img.set_pixel(x, y, Color(COR_FUNDO_2 if borda else cor, a))
	var t := ImageTexture.create_from_image(img)
	_cache_bolinha[cor] = t
	return t
