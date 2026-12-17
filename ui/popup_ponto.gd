## Cartão grande de PONTO na parte de cima da tela (abaixo do placar): "12 – 6" com o número
## de quem marcou pulando, uma pílula com como foi ("ACE!", "CORTADA!", "BLOQUEIO!", "ERRO",
## "NA LINHA!", "FORA", "REDE") e uma linha de detalhe. Entra com pulinho, some sozinho.
## Fica no centro-alto: nunca cobre os botões do canto de baixo. Não recebe toque.
class_name PopupPonto
extends Control

const COR_MARINHO := DesenhoChao.COR_MARINHO
const COR_OURO := DesenhoChao.COR_OURO
const COR_CORAL := DesenhoChao.COR_CORAL
const COR_BRANCO := DesenhoChao.COR_BRANCO
const COR_TEXTO := DesenhoChao.COR_TEXTO
const COR_APAGADO := Color(0.79, 0.81, 0.88, 0.55)
const COR_FUNDO := Color(0.078, 0.106, 0.18, 0.94)
const COR_SOMBRA := Color(0, 0, 0, 0.4)
const SOMBRA_PX := 10
const SOMBRA_DESLOC := Vector2(0, 5)

## Medidas (px na base 1280×720). TOPO fica abaixo do placar + etiqueta.
const TOPO := 104
const LARGURA := 340
const RAIO := 18
const BORDA := 3
const MARGEM := Vector2(18, 12)
const ESPACO := 4
const FONTE_PONTOS := 58
const FONTE_TITULO := 26
const FONTE_DETALHE := 15
const MARGEM_PILULA := Vector2(18, 3)
const RAIO_PILULA := 20

## Tempos (s): entrada, pulo do número, tempo total na tela e saída.
@export var tempo_visivel := 1.6
const TEMPO_ENTRADA := 0.28
const ATRASO_PULO := 0.16
const TEMPO_PULO := 0.12
const TEMPO_SAIDA := 0.25
## Escalas da animação e quanto o cartão sobe ao sair (px).
const ESCALA_ENTRADA := 0.6
const ESCALA_PULO := 1.4
const SUBIDA_SAIDA := 14.0

var _cartao: PanelContainer
var _estilo_cartao: StyleBoxFlat
var _nosso: Label
var _deles: Label
var _pilula: PanelContainer
var _titulo: Label
var _detalhe: Label
var _tween: Tween


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartao = PanelContainer.new()
	_cartao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartao.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_cartao.offset_left = -LARGURA / 2.0
	_cartao.offset_right = LARGURA / 2.0
	_cartao.offset_top = TOPO
	_cartao.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_estilo_cartao = PlacarHud.caixa(COR_FUNDO, RAIO, MARGEM)
	_estilo_cartao.set_border_width_all(BORDA)
	_estilo_cartao.shadow_color = COR_SOMBRA
	_estilo_cartao.shadow_size = SOMBRA_PX
	_estilo_cartao.shadow_offset = SOMBRA_DESLOC
	_cartao.add_theme_stylebox_override("panel", _estilo_cartao)
	_cartao.resized.connect(func(): _cartao.pivot_offset = _cartao.size / 2.0)
	add_child(_cartao)
	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_theme_constant_override("separation", ESPACO)
	_cartao.add_child(coluna)
	var linha := HBoxContainer.new()
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.add_child(linha)
	_nosso = PlacarHud.rotulo("0", FONTE_PONTOS, COR_OURO)
	_deles = PlacarHud.rotulo("0", FONTE_PONTOS, COR_CORAL)
	for l in [_nosso, _deles]:
		var lb: Label = l
		lb.resized.connect(func(): lb.pivot_offset = lb.size / 2.0)
	linha.add_child(_nosso)
	linha.add_child(PlacarHud.rotulo("  –  ", FONTE_PONTOS, COR_APAGADO))
	linha.add_child(_deles)
	_pilula = PanelContainer.new()
	_pilula.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pilula.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_titulo = PlacarHud.rotulo("", FONTE_TITULO, COR_MARINHO)
	_pilula.add_child(_titulo)
	coluna.add_child(_pilula)
	_detalhe = PlacarHud.rotulo("", FONTE_DETALHE, COR_TEXTO)
	coluna.add_child(_detalhe)
	visible = false


func mostrar(pontos_nosso: int, pontos_deles: int, nosso_marcou: bool, titulo: String,
		detalhe: String) -> void:
	var cor := COR_OURO if nosso_marcou else COR_CORAL
	_estilo_cartao.border_color = cor
	_pilula.add_theme_stylebox_override("panel", PlacarHud.caixa(cor, RAIO_PILULA, MARGEM_PILULA))
	_titulo.text = titulo
	_titulo.add_theme_color_override("font_color", COR_MARINHO if nosso_marcou else COR_BRANCO)
	_detalhe.text = detalhe
	_detalhe.visible = detalhe != ""
	# Quem marcou fica colorido; o outro apagado. O número de quem marcou começa no valor
	# antigo e troca no pulo (dá a sensação de "subiu um").
	var quem := _nosso if nosso_marcou else _deles
	var outro := _deles if nosso_marcou else _nosso
	_nosso.text = str(pontos_nosso)
	_deles.text = str(pontos_deles)
	quem.add_theme_color_override("font_color", cor)
	outro.add_theme_color_override("font_color", COR_APAGADO)
	var novo := str(pontos_nosso if nosso_marcou else pontos_deles)
	visible = true
	if _tween != null:
		_tween.kill()
	if not is_inside_tree():
		_cartao.scale = Vector2.ONE
		_cartao.modulate.a = 1.0
		return
	quem.text = str(maxi(int(novo) - 1, 0))
	quem.scale = Vector2.ONE
	_cartao.scale = Vector2.ONE * ESCALA_ENTRADA
	_cartao.modulate.a = 0.0
	_cartao.position.y = TOPO
	_tween = create_tween()
	_tween.tween_property(_cartao, "scale", Vector2.ONE, TEMPO_ENTRADA) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_cartao, "modulate:a", 1.0, TEMPO_ENTRADA * 0.5)
	_tween.tween_interval(ATRASO_PULO)
	_tween.tween_callback(func(): quem.text = novo)
	_tween.tween_property(quem, "scale", Vector2.ONE * ESCALA_PULO, TEMPO_PULO) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(quem, "scale", Vector2.ONE, TEMPO_PULO * 2.0) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var parado := tempo_visivel - TEMPO_ENTRADA - ATRASO_PULO - TEMPO_PULO * 3.0 - TEMPO_SAIDA
	_tween.tween_interval(maxf(parado, 0.0))
	_tween.tween_property(_cartao, "modulate:a", 0.0, TEMPO_SAIDA)
	_tween.parallel().tween_property(_cartao, "position:y", TOPO - SUBIDA_SAIDA, TEMPO_SAIDA)
	_tween.tween_callback(esconder)


func esconder() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	visible = false


## Texto atual do placar do cartão (para testes).
func texto_pontos() -> String:
	return "%s – %s" % [_nosso.text, _deles.text]
