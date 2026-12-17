## Tela de título provisória (Etapa 0): fundo azul-marinho, título dourado
## e a versão do jogo. Vira o menu principal nas próximas etapas.
extends Control

const COR_FUNDO := Color("141b2e")
const COR_OURO := Color("d9b45a")
const COR_TEXTO := Color("c9cfe0")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var fundo := ColorRect.new()
	fundo.color = COR_FUNDO
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)

	var coluna := VBoxContainer.new()
	coluna.set_anchors_preset(Control.PRESET_CENTER)
	coluna.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.grow_horizontal = Control.GROW_DIRECTION_BOTH
	coluna.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(coluna)

	coluna.add_child(_rotulo("VolleyTrainner", 72, COR_OURO))
	coluna.add_child(_rotulo("treino de vôlei em primeira pessoa", 28, COR_TEXTO))
	var versao := "v" + str(ProjectSettings.get_setting("application/config/version"))
	coluna.add_child(_rotulo(versao, 22, COR_TEXTO.darkened(0.3)))


func _rotulo(texto: String, tamanho: int, cor: Color) -> Label:
	var r := Label.new()
	r.text = texto
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_theme_font_size_override("font_size", tamanho)
	r.add_theme_color_override("font_color", cor)
	return r
