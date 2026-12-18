## Placar no topo da tela, no centro: duas pílulas (SEU TIME em ouro / ADVERSÁRIO em coral),
## pontos grandes, bolinhas de sets ganhos e uma etiqueta embaixo ("SET POINT", "MATCH POINT").
## Não recebe toque (não atrapalha os botões). O número pula quando muda.
class_name PlacarHud
extends Control

const COR_MARINHO := DesenhoChao.COR_MARINHO
const COR_OURO := DesenhoChao.COR_OURO
const COR_CORAL := DesenhoChao.COR_CORAL
const COR_BRANCO := DesenhoChao.COR_BRANCO
const COR_TEXTO := DesenhoChao.COR_TEXTO
## Fundo das pílulas (marinho quase opaco) e das bolinhas de set ainda não ganhas.
const COR_FUNDO := Color(0.078, 0.106, 0.18, 0.92)
const COR_SET_VAZIO := Color(0.79, 0.81, 0.88, 0.25)
## Sombra neutra (sem brilho colorido).
const COR_SOMBRA := Color(0, 0, 0, 0.35)
const SOMBRA_PX := 6
const SOMBRA_DESLOC := Vector2(0, 3)

## Medidas (px na base 1280×720).
const TOPO := 10
const ESPACO_PILULAS := 10
const RAIO_PILULA := 12
const BORDA := 2
const FONTE_NOME := 15
const FONTE_PONTOS := 32
const FONTE_TAG := 14
const LARGURA_PONTOS := 46
const MARGEM_CHIP := Vector2(10, 4)
const MARGEM_PILULA := Vector2(4, 4)
const TAM_SET := 9
const ESPACO_SET := 5
const ESPACO_TAG := 6
## Sets necessários para vencer (quantas bolinhas aparecem).
@export var sets_para_vencer := 2
## Pulinho do número quando muda.
const ESCALA_PULO := 1.3
const TEMPO_PULO := 0.12
## Negrito do texto (fonte padrão com "engrossar").
const NEGRITO := 0.7

static var _fonte_negrito: FontVariation

var _pontos_nosso: Label
var _pontos_deles: Label
var _sets_nosso: Array[Panel] = []
var _sets_deles: Array[Panel] = []
var _tag: PanelContainer
var _tag_texto: Label
var _estilo_set_cheio_nosso: StyleBoxFlat
var _estilo_set_cheio_deles: StyleBoxFlat
var _estilo_set_vazio: StyleBoxFlat
var _valores := Vector2i(-1, -1)
var _nome_nosso: Label
var _nome_deles: Label


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_estilo_set_cheio_nosso = caixa(COR_OURO, TAM_SET)
	_estilo_set_cheio_deles = caixa(COR_CORAL, TAM_SET)
	_estilo_set_vazio = caixa(COR_SET_VAZIO, TAM_SET)
	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_theme_constant_override("separation", ESPACO_TAG)
	coluna.set_anchors_preset(Control.PRESET_CENTER_TOP)
	coluna.grow_horizontal = Control.GROW_DIRECTION_BOTH
	coluna.position.y = TOPO
	add_child(coluna)
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	linha.add_theme_constant_override("separation", ESPACO_PILULAS)
	coluna.add_child(linha)
	_pontos_nosso = _criar_pilula(linha, "SEU TIME", COR_OURO, COR_MARINHO, true, _sets_nosso)
	_pontos_deles = _criar_pilula(linha, "ADVERSÁRIO", COR_CORAL, COR_BRANCO, false, _sets_deles)
	_tag = PanelContainer.new()
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tag.add_theme_stylebox_override("panel", caixa(COR_OURO, RAIO_PILULA, MARGEM_CHIP))
	_tag_texto = rotulo("", FONTE_TAG, COR_MARINHO)
	_tag.add_child(_tag_texto)
	coluna.add_child(_tag)
	atualizar(0, 0, 0, 0, "")


## Atualiza o placar. `tag` vazio esconde a etiqueta; `tag_nosso` escolhe a cor (ouro/coral).
func atualizar(nosso: int, deles: int, sets_nosso: int, sets_deles: int, tag: String,
		tag_nosso := true) -> void:
	if _valores.x >= 0 and nosso != _valores.x:
		_pular(_pontos_nosso)
	if _valores.y >= 0 and deles != _valores.y:
		_pular(_pontos_deles)
	_valores = Vector2i(nosso, deles)
	_pontos_nosso.text = str(nosso)
	_pontos_deles.text = str(deles)
	for i in _sets_nosso.size():
		_sets_nosso[i].add_theme_stylebox_override("panel",
			_estilo_set_cheio_nosso if i < sets_nosso else _estilo_set_vazio)
		_sets_deles[i].add_theme_stylebox_override("panel",
			_estilo_set_cheio_deles if i < sets_deles else _estilo_set_vazio)
	_tag.visible = tag != ""
	_tag_texto.text = tag
	_tag.add_theme_stylebox_override("panel",
		caixa(COR_OURO if tag_nosso else COR_CORAL, RAIO_PILULA, MARGEM_CHIP))
	_tag_texto.add_theme_color_override("font_color", COR_MARINHO if tag_nosso else COR_BRANCO)


## Troca os nomes dos times (o modo "Assistir" usa TIME A / TIME B).
func definir_nomes(nosso: String, deles: String) -> void:
	_nome_nosso.text = nosso
	_nome_deles.text = deles


func texto_pontos() -> String:
	return "%s – %s" % [_pontos_nosso.text, _pontos_deles.text]


## Pílula: [chip com o nome] [pontos] [bolinhas de set] (espelhada para o adversário).
func _criar_pilula(pai: Control, nome: String, cor: Color, cor_nome: Color, nosso: bool,
		sets: Array[Panel]) -> Label:
	var pilula := PanelContainer.new()
	pilula.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var estilo := caixa(COR_FUNDO, RAIO_PILULA, MARGEM_PILULA)
	estilo.border_color = cor
	estilo.set_border_width_all(BORDA)
	estilo.shadow_color = COR_SOMBRA
	estilo.shadow_size = SOMBRA_PX
	estilo.shadow_offset = SOMBRA_DESLOC
	pilula.add_theme_stylebox_override("panel", estilo)
	pai.add_child(pilula)
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", ESPACO_SET * 2)
	pilula.add_child(linha)
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_theme_stylebox_override("panel", caixa(cor, RAIO_PILULA - MARGEM_PILULA.x, MARGEM_CHIP))
	var r_nome := rotulo(nome, FONTE_NOME, cor_nome)
	chip.add_child(r_nome)
	if nosso:
		_nome_nosso = r_nome
	else:
		_nome_deles = r_nome
	var pontos := rotulo("0", FONTE_PONTOS, COR_BRANCO)
	pontos.custom_minimum_size.x = LARGURA_PONTOS
	pontos.resized.connect(func(): pontos.pivot_offset = pontos.size / 2.0)
	var bolinhas := VBoxContainer.new()
	bolinhas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bolinhas.alignment = BoxContainer.ALIGNMENT_CENTER
	bolinhas.add_theme_constant_override("separation", ESPACO_SET)
	for i in sets_para_vencer:
		var b := Panel.new()
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.custom_minimum_size = Vector2(TAM_SET, TAM_SET)
		bolinhas.add_child(b)
		sets.append(b)
	var ordem := [chip, pontos, bolinhas] if nosso else [bolinhas, pontos, chip]
	for c in ordem:
		linha.add_child(c)
	return pontos


func _pular(l: Label) -> void:
	if not is_inside_tree():
		return
	var t := create_tween()
	t.tween_property(l, "scale", Vector2.ONE * ESCALA_PULO, TEMPO_PULO) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "scale", Vector2.ONE, TEMPO_PULO * 2.0) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---- Ajudantes de estilo (usados também pelo PopupPonto) ----

## Caixa arredondada lisa (sem brilho), com margens internas opcionais.
static func caixa(cor: Color, raio: int, margem := Vector2.ZERO) -> StyleBoxFlat:
	var e := StyleBoxFlat.new()
	e.bg_color = cor
	e.set_corner_radius_all(raio)
	e.content_margin_left = margem.x
	e.content_margin_right = margem.x
	e.content_margin_top = margem.y
	e.content_margin_bottom = margem.y
	e.anti_aliasing = true
	return e


static func fonte_negrito() -> FontVariation:
	if _fonte_negrito == null:
		_fonte_negrito = FontVariation.new()
		_fonte_negrito.base_font = ThemeDB.fallback_font
		_fonte_negrito.variation_embolden = NEGRITO
	return _fonte_negrito


static func rotulo(texto: String, tamanho: int, cor: Color) -> Label:
	var r := Label.new()
	r.text = texto
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_theme_font_override("font", fonte_negrito())
	r.add_theme_font_size_override("font_size", tamanho)
	r.add_theme_color_override("font_color", cor)
	return r
