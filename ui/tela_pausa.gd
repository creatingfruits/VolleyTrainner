## Tela de PAUSA: congela a partida (get_tree().paused) e oferece continuar, configurações,
## como jogar, reiniciar e voltar ao menu. Ela mesma roda com o jogo pausado.
class_name TelaPausa
extends Control

signal continuar
signal configuracoes
signal como_jogar
signal reiniciar
signal menu
signal times

## Texto pequeno sob o título (ex.: placar atual).
var subtitulo := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(TemaUI.veu())
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var cartao := TemaUI.cartao(30)
	cartao.custom_minimum_size.x = 460
	centro.add_child(cartao)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 14)
	cartao.add_child(coluna)
	coluna.add_child(TemaUI.titulo("PAUSA", 52))
	if subtitulo != "":
		coluna.add_child(TemaUI.rotulo(subtitulo, 22, TemaUI.COR_FRACO))
	var itens := [["CONTINUAR", continuar, true], ["TIMES", times, false], ["CONFIGURAÇÕES", configuracoes, false],
		["COMO JOGAR", como_jogar, false], ["REINICIAR PARTIDA", reiniciar, false],
		["MENU PRINCIPAL", menu, false]]
	for item in itens:
		var b := TemaUI.botao(item[0], 26, item[2])
		var sinal: Signal = item[1]
		b.pressed.connect(func(): sinal.emit())
		coluna.add_child(b)
		if item[2]:
			b.grab_focus.call_deferred()
