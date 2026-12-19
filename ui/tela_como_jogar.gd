## Tela "COMO JOGAR": cartões em páginas explicando os controles e as regras.
## Cada página tem um desenho feito em código (celular com os botões ou quadra vista
## de cima/de lado) e poucas linhas de texto grande. Troca de página pelos botões,
## pelas bolinhas ou arrastando o dedo para os lados. Montada em código para celular
## deitado (base 1280×720, cresce com "expand").
class_name TelaComoJogar
extends Control

signal fechar

const COR_FUNDO := Color("141b2e")
const COR_CARTAO := Color("1b2440")
const COR_BORDA := Color("2a3558")
const COR_OURO := Color("d9b45a")
const COR_TEXTO := Color("c9cfe0")
const COR_FRACO := Color("8c95b3")
const COR_BRANCO := Color("f2f4fa")

const FONTE_CHAMADA := 22
const FONTE_TITULO := 42
const FONTE_LINHA := 25
const FONTE_SUBTITULO := 22
const FONTE_BOTAO := 24
const MARGEM_H := 36
const MARGEM_V := 22
const ESPACO := 16
const RAIO := 12
const PADDING_CARTAO := 22
const LARGURA_BOTAO_NAV := 230
## Arrasto horizontal mínimo (px) para trocar de página.
const DESLIZE_MINIMO := 90.0
const DURACAO_TROCA := 0.18

## Páginas: título, desenho e linhas. [b]…[/b] vira destaque dourado;
## linha que começa com "# " vira subtítulo.
const PAGINAS := [
	{"titulo": "Movimento", "desenho": "movimento", "linhas": [
		"[b]Andar:[/b] arraste o dedo na metade [b]esquerda[/b]. O joystick aparece onde você tocar.",
		"[b]Olhar e mirar:[/b] arraste na metade [b]direita[/b].",
		"A [b]mira[/b] no centro decide para onde vai a bola. Um [b]marcador[/b] no chão mostra onde ela vai cair.",
		"O botão grande é de [b]AÇÃO[/b]: o nome dele muda sozinho (SACAR, RECEBER, LEVANTAR, PULAR, ATACAR, BATER, BLOQUEAR).",
		"Ao apertar RECEBER ou LEVANTAR você [b]assume a bola[/b] (os bots saem da frente) e o corpo é puxado de leve até ela.",
		"O [b]anel em volta da bola[/b] mostra onde ela está e a distância; fica [b]dourado[/b] quando já dá para alcançar. Fora da tela, uma seta aponta para ela.",
	]},
	{"titulo": "Saque", "desenho": "saque", "linhas": [
		"[b]1.[/b] Toque no botão pequeno para trocar o tipo: [b]BAIXO[/b], [b]CIMA[/b] ou [b]VIAGEM[/b].",
		"[b]2.[/b] Mire com o dedo direito: o marcador e o arco mostram onde a bola vai cair.",
		"[b]3. SEGURE SACAR[/b] para encher a barra de força.",
		"[b]4. SOLTE[/b] quando a barra estiver na [b]faixa dourada[/b].",
		"O personagem lança e bate sozinho. Na Viagem ele também salta sozinho.",
	]},
	{"titulo": "Recepção (manchete)", "desenho": "recepcao", "linhas": [
		"Vá até a bola e aperte [b]RECEBER[/b] quando ela estiver chegando. O tempo fica mais lento para você ajustar.",
		"A bola vai para o [b]marcador dourado[/b]: a zona do levantador.",
		"Se for o [b]3º toque[/b] do seu time, ela vai para a [b]mira[/b].",
	]},
	{"titulo": "Levantamento (toque)", "desenho": "levantamento", "linhas": [
		"Para onde levantar? Vale para onde você [b]olha[/b]: para a ponta esquerda, direita, curta no meio, ou até de costas. O alvo [b]dourado[/b] no chão é o escolhido.",
		"Como levantador, dois botões pequenos ficam SEMPRE à vista: a [b]altura[/b] (RÁPIDA, MÉDIA, ALTA) e [b]2ª BOLA[/b] (passar de segunda para o outro lado). Deixe a jogada escolhida antes da bola chegar.",
		"O botão fixo [b]RECEBER[/b] está sempre na tela: aperte para receber (manchete) em qualquer posição.",
		"Como atacante, os três botões pequenos escolhem a [b]FORÇA[/b] (suave, média, forte), o [b]EFEITO[/b] na bola (reto, esquerda, direita, baixo) e a [b]FINTA[/b] (toquinho por cima do bloqueio). A escolha vale até você mudar.",
		"Aperte [b]LEVANTAR[/b] quando a bola estiver chegando: o toque sai no melhor ponto. Apertou de novo? Ele toca [b]na hora[/b].",
	]},
	{"titulo": "Ataque e bloqueio", "desenho": "ataque", "linhas": [
		"Corra para a rede e [b]SEGURE PULAR/ATACAR[/b] para carregar o pulo. [b]SOLTE[/b] para saltar.",
		"No ar o tempo fica em [b]câmera lenta[/b]: mire com o dedo direito. A batida sai sozinha quando a bola passa pela mão — ou aperte [b]BATER[/b] de novo para bater na hora.",
		"[b]BLOQUEAR:[/b] perto da rede e parado, com a bola do adversário: o botão vira BLOQUEAR. As mãos sobem.",
		"[b]MERGULHO:[/b] mergulho na direção do joystick.",
	]},
	{"titulo": "Regras e dicas", "desenho": "regras", "linhas": [
		"# REGRAS DO 4x4",
		"[b]1 set de 15[/b] (vantagem de 2). Até [b]3 toques[/b] por lado.",
		"A bola passa por cima da rede, [b]entre as antenas[/b].",
		"Tocar na rede ou invadir é [b]falta[/b].",
		"# DICAS",
		"Pule no tempo certo: bata no [b]pico[/b] do pulo.",
		"Leia o atacante: [b]ombro, quadril e passada[/b] mostram a direção.",
	]},
]

var pagina := 0

var _montado := false
var _fonte_negrito: FontVariation
var _chamada: Label
var _titulo: Label
var _corpo: HBoxContainer
var _desenho: Ilustracao
var _linhas: VBoxContainer
var _pontos: PontosPagina
var _botao_voltar: Button
var _botao_avancar: Button
var _inicio_toque := Vector2.ZERO
var _tocando := false


func _ready() -> void:
	montar()


## Monta a tela (chamado sozinho no _ready; os testes podem chamar direto).
func montar() -> void:
	if _montado:
		return
	_montado = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_fonte_negrito = FontVariation.new()
	_fonte_negrito.base_font = ThemeDB.fallback_font
	_fonte_negrito.variation_embolden = 0.7

	var fundo := ColorRect.new()
	fundo.color = COR_FUNDO
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var margem := MarginContainer.new()
	margem.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		margem.add_theme_constant_override("margin_" + lado, MARGEM_H)
	for lado in ["top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, MARGEM_V)
	add_child(margem)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", ESPACO)
	margem.add_child(coluna)
	coluna.add_child(_cabecalho())
	coluna.add_child(_montar_corpo())
	coluna.add_child(_rodape())
	_mostrar_pagina(false)


func total_paginas() -> int:
	return PAGINAS.size()


func proxima() -> void:
	if pagina >= total_paginas() - 1:
		fechar_tela()
	else:
		ir_para(pagina + 1)


func anterior() -> void:
	ir_para(pagina - 1)


func ir_para(i: int) -> void:
	var nova := clampi(i, 0, total_paginas() - 1)
	if nova == pagina:
		return
	pagina = nova
	_mostrar_pagina(true)


func fechar_tela() -> void:
	fechar.emit()


# ---------------- Montagem ----------------

func _cabecalho() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", ESPACO)
	var titulos := VBoxContainer.new()
	titulos.add_theme_constant_override("separation", 0)
	titulos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chamada = _rotulo("", FONTE_CHAMADA, COR_OURO)
	titulos.add_child(_chamada)
	_titulo = _rotulo("", FONTE_TITULO, COR_BRANCO)
	_titulo.add_theme_font_override("font", _fonte_negrito)
	titulos.add_child(_titulo)
	h.add_child(titulos)
	var botao_fechar := _botao("FECHAR  ✕", false)
	botao_fechar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	botao_fechar.pressed.connect(fechar_tela)
	h.add_child(botao_fechar)
	return h


func _montar_corpo() -> Control:
	_corpo = HBoxContainer.new()
	_corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_corpo.add_theme_constant_override("separation", ESPACO + 4)
	var painel_desenho := _cartao()
	painel_desenho.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	painel_desenho.size_flags_stretch_ratio = 0.95
	_desenho = Ilustracao.new()
	_desenho.fonte_negrito = _fonte_negrito
	_desenho.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desenho.size_flags_vertical = Control.SIZE_EXPAND_FILL
	painel_desenho.add_child(_desenho)
	_corpo.add_child(painel_desenho)
	var painel_texto := _cartao()
	painel_texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	painel_texto.size_flags_stretch_ratio = 1.05
	_linhas = VBoxContainer.new()
	_linhas.alignment = BoxContainer.ALIGNMENT_CENTER
	_linhas.add_theme_constant_override("separation", ESPACO)
	painel_texto.add_child(_linhas)
	_corpo.add_child(painel_texto)
	return _corpo


func _rodape() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", ESPACO)
	_botao_voltar = _botao("◀  VOLTAR", false)
	_botao_voltar.custom_minimum_size.x = LARGURA_BOTAO_NAV
	_botao_voltar.pressed.connect(anterior)
	h.add_child(_botao_voltar)
	_pontos = PontosPagina.new()
	_pontos.total = total_paginas()
	_pontos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pontos.escolhido.connect(ir_para)
	h.add_child(_pontos)
	_botao_avancar = _botao("PRÓXIMO  ▶", true)
	_botao_avancar.custom_minimum_size.x = LARGURA_BOTAO_NAV
	_botao_avancar.pressed.connect(proxima)
	h.add_child(_botao_avancar)
	return h


func _mostrar_pagina(animar: bool) -> void:
	var p: Dictionary = PAGINAS[pagina]
	_chamada.text = "COMO JOGAR  ·  %d de %d" % [pagina + 1, total_paginas()]
	_titulo.text = p["titulo"]
	_desenho.tipo = p["desenho"]
	_desenho.queue_redraw()
	for filho in _linhas.get_children():
		_linhas.remove_child(filho)
		filho.queue_free()
	# Páginas com muitas linhas ficam um pouco mais juntas para caber em 1280×720.
	_linhas.add_theme_constant_override("separation", ESPACO if p["linhas"].size() <= 5 else ESPACO - 6)
	for linha in p["linhas"]:
		_linhas.add_child(_linha_texto(linha))
	_pontos.atual = pagina
	_pontos.queue_redraw()
	var primeira := pagina == 0
	_botao_voltar.disabled = primeira
	_botao_voltar.modulate.a = 0.35 if primeira else 1.0
	var ultima := pagina == total_paginas() - 1
	_botao_avancar.text = "ENTENDI!  ✓" if ultima else "PRÓXIMO  ▶"
	if animar and is_inside_tree():
		_corpo.modulate.a = 0.0
		create_tween().tween_property(_corpo, "modulate:a", 1.0, DURACAO_TROCA)


func _linha_texto(texto: String) -> Control:
	if texto.begins_with("# "):
		var sub := _rotulo(texto.substr(2), FONTE_SUBTITULO, COR_OURO)
		sub.add_theme_font_override("font", _fonte_negrito)
		return sub
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var marca := MarcaLinha.new()
	marca.custom_minimum_size = Vector2(12, FONTE_LINHA * 1.3)
	marca.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(marca)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_font_size_override("normal_font_size", FONTE_LINHA)
	r.add_theme_font_size_override("bold_font_size", FONTE_LINHA)
	r.add_theme_font_override("bold_font", _fonte_negrito)
	r.add_theme_color_override("default_color", COR_TEXTO)
	r.add_theme_constant_override("line_separation", 4)
	var ouro := COR_OURO.to_html(false)
	r.text = texto.replace("[b]", "[color=#%s][b]" % ouro).replace("[/b]", "[/b][/color]")
	h.add_child(r)
	return h


func _cartao() -> PanelContainer:
	var p := PanelContainer.new()
	var e := StyleBoxFlat.new()
	e.bg_color = COR_CARTAO
	e.border_color = COR_BORDA
	e.set_border_width_all(1)
	e.set_corner_radius_all(RAIO)
	e.set_content_margin_all(PADDING_CARTAO)
	p.add_theme_stylebox_override("panel", e)
	return p


func _botao(texto: String, principal: bool) -> Button:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", FONTE_BOTAO)
	b.add_theme_font_override("font", _fonte_negrito)
	for estado in ["normal", "hover", "pressed", "disabled"]:
		var e := StyleBoxFlat.new()
		e.bg_color = COR_OURO if principal else COR_CARTAO
		e.border_color = COR_OURO
		e.set_border_width_all(0 if principal else 2)
		e.set_corner_radius_all(RAIO)
		e.content_margin_left = 26
		e.content_margin_right = 26
		e.content_margin_top = 12
		e.content_margin_bottom = 12
		if estado == "pressed":
			e.bg_color = e.bg_color.darkened(0.15)
		b.add_theme_stylebox_override(estado, e)
	var cor := COR_FUNDO if principal else COR_OURO
	for nome in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(nome, cor)
	return b


func _rotulo(texto: String, tamanho: int, cor: Color) -> Label:
	var r := Label.new()
	r.text = texto
	r.add_theme_font_size_override("font_size", tamanho)
	r.add_theme_color_override("font_color", cor)
	return r


# ---------------- Deslizar o dedo ----------------

func _input(evento: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if evento is InputEventScreenTouch and evento.index == 0:
		if evento.pressed:
			_tocando = true
			_inicio_toque = evento.position
		elif _tocando:
			_tocando = false
			_deslizar(evento.position - _inicio_toque)
	elif evento is InputEventKey and evento.pressed and not evento.echo:
		match evento.keycode:
			KEY_RIGHT: proxima()
			KEY_LEFT: anterior()
			KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				fechar_tela()


## Arrasto para a esquerda = próxima página; para a direita = anterior.
func _deslizar(delta: Vector2) -> void:
	if absf(delta.x) < DESLIZE_MINIMO or absf(delta.x) < absf(delta.y) * 1.5:
		return
	if delta.x < 0.0:
		if pagina < total_paginas() - 1:
			ir_para(pagina + 1)
	else:
		anterior()


# ---------------- Pecinhas desenhadas ----------------

## Marcador dourado no começo de cada linha.
class MarcaLinha extends Control:
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.55)
		draw_circle(c, 5.0, COR_OURO)


## Bolinhas das páginas (toque numa bolinha pula para a página).
class PontosPagina extends Control:
	signal escolhido(i: int)
	const PASSO := 34.0
	var total := 1
	var atual := 0

	func _init() -> void:
		custom_minimum_size = Vector2(PASSO * 6, 40)

	func _centro(i: int) -> Vector2:
		var largura := PASSO * (total - 1)
		return Vector2(size.x * 0.5 - largura * 0.5 + PASSO * i, size.y * 0.5)

	func _draw() -> void:
		for i in total:
			var c := _centro(i)
			if i == atual:
				draw_rect(Rect2(c - Vector2(14, 6), Vector2(28, 12)), COR_OURO)
				draw_circle(c - Vector2(14, 0), 6.0, COR_OURO)
				draw_circle(c + Vector2(14, 0), 6.0, COR_OURO)
			else:
				draw_circle(c, 6.0, Color(COR_TEXTO, 0.35))

	func _gui_input(evento: InputEvent) -> void:
		if evento is InputEventMouseButton and evento.pressed:
			for i in total:
				if evento.position.distance_to(_centro(i)) < PASSO * 0.5:
					escolhido.emit(i)


## Desenho de cada página, feito numa caixa de 600×420 e escalado para caber.
class Ilustracao extends Control:
	const W := 600.0
	const H := 420.0
	const COR_CEU := Color("1d2848")
	const COR_CHAO := Color("27365f")
	const COR_QUADRA := Color("34477c")
	const COR_FORA := Color("223055")
	const COR_LINHA := Color(0.92, 0.94, 1.0, 0.85)
	const COR_NOS := Color("6f9bff")
	const COR_ELES := Color("e07a6a")

	var tipo := "movimento"
	var fonte_negrito: Font
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var s := minf(size.x / W, size.y / H)
		var desloc := (size - Vector2(W, H) * s) * 0.5
		if tipo in ["movimento", "saque"]:
			desloc.y -= 24.0 * s  # celular + faixa de passos ocupam 56–412: centraliza
		draw_set_transform(desloc, 0.0, Vector2(s, s))
		match tipo:
			"movimento": _movimento()
			"saque": _saque()
			"recepcao": _recepcao()
			"levantamento": _levantamento()
			"ataque": _ataque()
			"regras": _regras()
		draw_set_transform(Vector2.ZERO)

	# ---- páginas ----

	func _movimento() -> void:
		var tela := _celular()
		_chao_perspectiva(tela)
		# Linha que divide as duas metades.
		var x_meio := tela.get_center().x
		_tracejada(Vector2(x_meio, tela.position.y + 12), Vector2(x_meio, tela.end.y - 12),
			Color(1, 1, 1, 0.25), 2.0, 10.0)
		# Esquerda: joystick.
		var cj := Vector2(150, 262)
		var giro := Vector2(cos(_t * 1.6), sin(_t * 1.6) * 0.6) * 26.0
		draw_circle(cj, 50.0, Color(0.05, 0.07, 0.14, 0.55))
		draw_arc(cj, 50.0, 0.0, TAU, 48, Color(1, 1, 1, 0.7), 3.0)
		draw_circle(cj + giro, 20.0, Color(1, 1, 1, 0.75))
		_dedo(cj + giro)
		_texto(Vector2(150, 132), "ANDAR", 30, COR_OURO, true)
		_texto(Vector2(150, 164), "arraste aqui", 22, COR_TEXTO)
		# Direita: olhar/mirar.
		var cd := Vector2(420, 262)
		_seta(cd + Vector2(-12, 0), cd + Vector2(-62, 0), COR_TEXTO, 3.0)
		_seta(cd + Vector2(12, 0), cd + Vector2(62, 0), COR_TEXTO, 3.0)
		_seta(cd + Vector2(0, -12), cd + Vector2(0, -50), COR_TEXTO, 3.0)
		_seta(cd + Vector2(0, 12), cd + Vector2(0, 50), COR_TEXTO, 3.0)
		_dedo(cd + Vector2(sin(_t * 2.0) * 14.0, 0))
		_texto(Vector2(436, 132), "OLHAR / MIRAR", 28, COR_OURO, true)
		_texto(Vector2(436, 164), "arraste aqui", 22, COR_TEXTO)
		# Mira no centro e marcador no chão.
		var mira := Vector2(x_meio, 214)
		_mira(mira)
		_marcador(Vector2(x_meio, 300), 30.0)
		_tracejada(mira + Vector2(0, 14), Vector2(x_meio, 290), Color(COR_OURO, 0.8), 2.0, 6.0)
		_texto(Vector2(x_meio, 340), "onde a bola cai", 20, COR_OURO)
		# Botão MINHA! piscando (sugestão do momento).
		_botao_jogo(Vector2(tela.end.x - 48, tela.end.y - 46), 38.0, "MINHA!", true)
		_texto(Vector2(tela.end.x - 48, tela.end.y - 96), "pisca", 20, COR_OURO, true)
		_passos(["ESQUERDA = ANDAR", "DIREITA = OLHAR"], 376.0)

	func _saque() -> void:
		var tela := _celular()
		_chao_perspectiva(tela)
		# Quadra adversária e rede em perspectiva.
		var rede_y := 168.0
		var fundo_y := 120.0
		var quadra := PackedVector2Array([Vector2(214, fundo_y), Vector2(386, fundo_y),
			Vector2(430, rede_y), Vector2(170, rede_y)])
		draw_colored_polygon(quadra, COR_QUADRA)
		quadra.append(quadra[0])
		draw_polyline(quadra, COR_LINHA, 2.0)
		draw_line(Vector2(170, rede_y), Vector2(70, tela.end.y), COR_LINHA, 2.0)
		draw_line(Vector2(430, rede_y), Vector2(530, tela.end.y), COR_LINHA, 2.0)
		_rede_frente(Vector2(150, rede_y), Vector2(450, rede_y), 26.0)
		# Arco da trajetória até o marcador.
		var alvo := Vector2(330, 140)
		var inicio := Vector2(270, 334)
		var controle := Vector2(240, 30)
		var pontos := PackedVector2Array()
		for i in 25:
			var k := i / 24.0
			pontos.append(inicio.lerp(controle, k).lerp(controle.lerp(alvo, k), k))
		for i in range(0, 24, 2):
			draw_line(pontos[i], pontos[i + 1], Color(1, 1, 1, 0.85), 3.0)
		_marcador(alvo, 26.0)
		var k_bola := fmod(_t * 0.5, 1.0)
		draw_circle(inicio.lerp(controle, k_bola).lerp(controle.lerp(alvo, k_bola), k_bola), 8.0,
			Color("f4e6b8"))
		# Tipos de saque.
		var tipos := ["Por baixo", "Por cima", "Viagem"]
		for i in tipos.size():
			var r := Rect2(Vector2(38, 92 + i * 42), Vector2(124, 34))
			_pilula(r, tipos[i], i == 1)
		# Barra de força e botão SACAR.
		var barra := Rect2(Vector2(440, 210), Vector2(20, 112))
		draw_rect(barra, Color(0.05, 0.07, 0.14, 0.8))
		var carga := 0.5 + 0.5 * absf(sin(_t * 1.3))
		var faixa := Rect2(Vector2(barra.position.x, barra.position.y + 18), Vector2(20, 18))
		var cheio := barra.size.y * carga
		draw_rect(Rect2(Vector2(barra.position.x, barra.end.y - cheio), Vector2(20, cheio)),
			Color(1, 1, 1, 0.8))
		draw_rect(faixa, Color(COR_OURO, 0.9))
		draw_rect(barra, Color(1, 1, 1, 0.6), false, 2.0)
		_seta(Vector2(404, faixa.get_center().y), Vector2(434, faixa.get_center().y), COR_OURO, 3.0)
		_texto(Vector2(398, faixa.get_center().y + 7), "SOLTE", 20, COR_OURO, true, 1)
		var c_sacar := Vector2(510, 270)
		_botao_jogo(c_sacar, 44.0, "SACAR", true)
		draw_arc(c_sacar, 52.0, -PI * 0.5, -PI * 0.5 + TAU * carga, 40, Color(1, 1, 1, 0.9), 5.0)
		_dedo(c_sacar + Vector2(26, 30))
		_texto(Vector2(510, 204), "SEGURE", 22, COR_OURO, true)
		_passos(["1 TIPO", "2 MIRA", "3 SEGURE", "4 SOLTE"], 376.0)

	func _recepcao() -> void:
		var q := Rect2(Vector2(40, 40), Vector2(500, 250))
		_quadra_cima(q)
		var jogador := Vector2(118, 226)
		var alvo := Vector2(262, 128)
		# Bola chegando do adversário.
		var saida := Vector2(500, 240)
		var meio := Vector2(320, 280)
		_curva_tracejada(saida, meio, jogador, Color(1, 1, 1, 0.8))
		var k := fmod(_t * 0.6, 1.0)
		draw_circle(saida.lerp(meio, k).lerp(meio.lerp(jogador, k), k), 8.0, Color("f4e6b8"))
		# Para onde a manchete manda.
		_seta(jogador + Vector2(10, -10), alvo + Vector2(-20, 14), COR_OURO, 5.0)
		_marcador(alvo, 28.0)
		_texto(alvo + Vector2(-50, -24), "LEVANTADOR", 20, COR_OURO, true)
		# 3º toque: vai para a mira.
		_texto(Vector2(470, 222), "bola vem", 20, COR_TEXTO)
		_tracejada(jogador + Vector2(14, -8), Vector2(440, 82), Color(COR_TEXTO, 0.6), 2.0, 8.0)
		_mira(Vector2(450, 76))
		_texto(Vector2(460, 114), "3º toque: mira", 20, COR_TEXTO)
		_atleta_cima(jogador, COR_NOS)
		_texto(jogador + Vector2(0, 42), "VOCÊ", 20, COR_BRANCO, true)
		_botao_jogo(Vector2(530, 360), 52.0, "MANCHETE", true)

	func _levantamento() -> void:
		# Meia quadra vista de cima, rede em cima.
		var q := Rect2(Vector2(110, 76), Vector2(340, 300))
		draw_rect(Rect2(Vector2(q.position.x - 30, 20), Vector2(q.size.x + 60, q.end.y + 22 - 20)), COR_FORA)
		draw_rect(q, COR_QUADRA)
		draw_rect(q, COR_LINHA, false, 2.0)
		draw_line(Vector2(q.position.x, q.position.y + 100), Vector2(q.end.x, q.position.y + 100),
			Color(COR_LINHA, 0.5), 2.0)
		draw_rect(Rect2(Vector2(q.position.x - 20, q.position.y - 5), Vector2(q.size.x + 40, 10)),
			Color("e8ecf8"))
		_texto(Vector2(q.get_center().x, 52), "REDE", 20, COR_FRACO, true)
		var levantador := Vector2(340, 196)
		var alvos := [["PONTA ESQ.", Vector2(160, 118)], ["FRENTE", Vector2(282, 112)],
			["PONTA DIR.", Vector2(404, 118)], ["FUNDO", Vector2(260, 322)]]
		var escolhido := int(fmod(_t * 0.5, 2.0))  # alterna entre ponta esq. e frente
		var dir: Vector2 = (alvos[escolhido][1] - levantador).normalized()
		var cone := PackedVector2Array([levantador, levantador + dir.rotated(-0.3) * 190,
			levantador + dir.rotated(0.3) * 190])
		draw_colored_polygon(cone, Color(1, 1, 1, 0.08))
		for i in alvos.size():
			var p: Vector2 = alvos[i][1]
			var nome: String = alvos[i][0]
			var y_rotulo := p.y + 44.0 if i != 3 else p.y - 30.0
			if i == escolhido:
				_marcador(p, 32.0)
				_seta(levantador + dir * 22.0, p - dir * 30.0, COR_OURO, 4.0)
				_texto(Vector2(p.x, y_rotulo), nome, 20, COR_OURO, true)
			else:
				_elipse(p, Vector2(26, 11), Color(1, 1, 1, 0.6), false)
				_texto(Vector2(p.x, y_rotulo), nome, 20, COR_TEXTO)
		_atleta_cima(levantador, COR_NOS)
		_texto(levantador + Vector2(0, 42), "VOCÊ", 20, COR_BRANCO, true)
		_texto(levantador + Vector2(0, 64), "olhe para o alvo", 19, COR_TEXTO)
		_botao_jogo(Vector2(530, 360), 40.0, "TOQUE", true)

	func _ataque() -> void:
		# Vista de lado: chão, rede e o salto.
		var chao := 350.0
		draw_rect(Rect2(Vector2(0, chao), Vector2(W, H - chao)), COR_CHAO)
		draw_line(Vector2(0, chao), Vector2(W, chao), COR_LINHA, 2.0)
		var x_rede := 400.0
		draw_line(Vector2(x_rede, 150), Vector2(x_rede, chao), Color("9aa3c0"), 4.0)
		draw_rect(Rect2(Vector2(x_rede - 3, 150), Vector2(6, 62)), Color(1, 1, 1, 0.35))
		draw_rect(Rect2(Vector2(x_rede - 4, 146), Vector2(8, 8)), Color("e8ecf8"))
		_texto(Vector2(x_rede, chao + 30), "REDE", 20, COR_FRACO, true)
		# Corrida.
		for i in 3:
			_chevron(Vector2(112.0 + i * 28.0, chao - 14), COR_TEXTO)
		_texto(Vector2(120, chao + 30), "corra e SEGURE", 20, COR_OURO, true)
		_boneco(Vector2(56, chao), false)
		# Salto: decolagem, pico, câmera lenta.
		var decola := Vector2(244, chao)
		var pico_y := 170.0
		var pousa := Vector2(376, chao)
		var trajeto := PackedVector2Array()
		for i in 31:
			var k := i / 30.0
			var y := chao - (chao - pico_y) * (1.0 - pow(2.0 * k - 1.0, 2.0))
			trajeto.append(Vector2(lerpf(decola.x, pousa.x, k), y))
		var pico := trajeto[15]
		draw_polyline(trajeto.slice(9, 22), Color(COR_OURO, 0.35), 18.0)
		for i in range(0, 30, 2):
			draw_line(trajeto[i], trajeto[i + 1], Color(1, 1, 1, 0.7), 3.0)
		_texto(Vector2(decola.x, chao + 30), "SOLTE", 20, COR_OURO, true)
		_seta(decola + Vector2(-4, -6), decola + Vector2(4, -46), COR_OURO, 3.0)
		_boneco(Vector2(pico.x, pico.y + 92), true)
		var mao := Vector2(pico.x + 16, pico.y - 6)
		_estrela(mao + Vector2(4, -8), 14.0, COR_OURO)
		_texto(Vector2(pico.x - 2, pico.y - 64), "CÂMERA LENTA", 20, COR_OURO, true)
		_texto(Vector2(pico.x - 2, pico.y - 40), "mire com o dedo", 19, COR_TEXTO)
		# Bola atacada para o outro lado.
		var destino := Vector2(560, chao - 8)
		_seta(mao + Vector2(14, 4), destino + Vector2(-8, -10), COR_BRANCO, 4.0)
		draw_circle(destino, 9.0, Color("f4e6b8"))
		_texto(Vector2(500, 190), "no pico =", 20, COR_OURO, true)
		_texto(Vector2(500, 212), "mais forte", 20, COR_OURO, true)
		# Botão ATAQUE com anel de carga.
		var c := Vector2(62, 64)
		var carga := fmod(_t * 0.7, 1.0)
		_botao_jogo(c, 42.0, "ATAQUE", true)
		draw_arc(c, 50.0, -PI * 0.5, -PI * 0.5 + TAU * carga, 40, Color(1, 1, 1, 0.9), 5.0)
		_texto(Vector2(124, 58), "segure = carrega", 20, COR_TEXTO, false, -1)
		_texto(Vector2(124, 82), "solte = salta", 20, COR_TEXTO, false, -1)

	func _regras() -> void:
		var q := Rect2(Vector2(40, 96), Vector2(520, 260))
		_quadra_cima(q)
		# Placar do set.
		var chip := Rect2(Vector2(190, 18), Vector2(220, 46))
		_caixa(chip, COR_OURO, true)
		_texto(Vector2(300, 50), "SET DE 15", 24, Color("141b2e"), true)
		# Três toques do nosso lado e a bola passando entre as antenas.
		var t1 := Vector2(110, 290)
		var t2 := Vector2(250, 176)
		var t3 := Vector2(180, 150)
		var outro := Vector2(470, 250)
		_seta(t1, t2, COR_OURO, 3.0, 20.0)
		_seta(t2, t3, COR_OURO, 3.0, 20.0)
		_seta(t3, outro, COR_BRANCO, 4.0, 20.0)
		for par in [[t1, "1"], [t2, "2"], [t3, "3"]]:
			draw_circle(par[0], 17.0, COR_OURO)
			_texto(par[0] + Vector2(0, 8), par[1], 22, Color("141b2e"), true)
		_texto(Vector2(160, 338), "até 3 toques", 20, COR_OURO, true)
		_texto(Vector2(q.get_center().x + 86, q.position.y - 14), "ANTENA", 20, COR_ELES, true)
		_texto(Vector2(470, 290), "falta: tocar na", 20, COR_TEXTO)
		_texto(Vector2(470, 312), "rede ou invadir", 20, COR_TEXTO)

	# ---- elementos ----

	## Celular deitado; devolve o retângulo da tela.
	func _celular() -> Rect2:
		var corpo := Rect2(Vector2(6, 56), Vector2(588, 304))
		_caixa(corpo, Color("0c1120"), true, 28.0)
		_caixa(corpo, Color("3a4670"), false, 28.0, 3.0)
		var tela := corpo.grow(-16)
		_caixa(tela, COR_CEU, true, 14.0)
		return tela

	func _chao_perspectiva(tela: Rect2) -> void:
		var horizonte := tela.position.y + tela.size.y * 0.38
		var chao := PackedVector2Array([Vector2(tela.position.x, horizonte),
			Vector2(tela.end.x, horizonte), Vector2(tela.end.x, tela.end.y - 10),
			Vector2(tela.end.x - 10, tela.end.y), Vector2(tela.position.x + 10, tela.end.y),
			Vector2(tela.position.x, tela.end.y - 10)])
		draw_colored_polygon(chao, COR_CHAO)

	func _quadra_cima(q: Rect2) -> void:
		draw_rect(q.grow(22), COR_FORA)
		draw_rect(q, COR_QUADRA)
		draw_rect(q, COR_LINHA, false, 2.0)
		var meio := q.get_center().x
		var tres := q.size.x / 6.0  # linha de 3 m numa quadra de 18 m
		for x in [meio - tres, meio + tres]:
			draw_line(Vector2(x, q.position.y), Vector2(x, q.end.y), Color(COR_LINHA, 0.5), 2.0)
		draw_line(Vector2(meio, q.position.y - 14), Vector2(meio, q.end.y + 14), Color("e8ecf8"), 6.0)
		for y in [q.position.y, q.end.y]:
			draw_circle(Vector2(meio, y), 7.0, COR_ELES)
			draw_circle(Vector2(meio, y), 3.0, COR_BRANCO)
		_texto(Vector2(q.position.x + q.size.x * 0.25, q.end.y + 18), "SEU LADO", 20, COR_FRACO, true)
		_texto(Vector2(q.position.x + q.size.x * 0.75, q.end.y + 18), "ADVERSÁRIO", 20, COR_FRACO, true)

	func _rede_frente(a: Vector2, b: Vector2, altura: float) -> void:
		draw_rect(Rect2(Vector2(a.x, a.y - altura), Vector2(b.x - a.x, altura)), Color(0.05, 0.06, 0.1, 0.55))
		var x := a.x
		while x <= b.x:
			draw_line(Vector2(x, a.y - altura), Vector2(x, a.y), Color(1, 1, 1, 0.18), 1.0)
			x += 10.0
		draw_line(Vector2(a.x, a.y - altura), Vector2(b.x, b.y - altura), Color("e8ecf8"), 4.0)
		for p in [a, b]:
			draw_line(Vector2(p.x, p.y - altura - 22), Vector2(p.x, p.y), COR_ELES, 3.0)

	## Botão redondo igual ao do jogo (aro dourado; em destaque, aro pulsando).
	func _botao_jogo(c: Vector2, r: float, rotulo: String, destaque: bool) -> void:
		if destaque:
			var onda := fmod(_t * 0.9, 1.0)
			draw_arc(c, r + 4.0 + onda * 16.0, 0.0, TAU, 48, Color(COR_OURO, 0.6 * (1.0 - onda)), 3.0)
		draw_circle(c, r, Color(0.08, 0.11, 0.2, 0.85))
		var aro := 3.0 + (2.5 * (0.5 + 0.5 * sin(_t * 6.0)) if destaque else 0.0)
		draw_arc(c, r, 0.0, TAU, 48, COR_OURO, aro)
		var tam := 19
		while tam > 12 and fonte_negrito.get_string_size(rotulo, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > r * 1.6:
			tam -= 1
		_texto(c + Vector2(0, tam * 0.36), rotulo, tam, COR_BRANCO, true)

	func _pilula(r: Rect2, texto: String, ativo: bool) -> void:
		_caixa(r, COR_OURO if ativo else Color(0.08, 0.11, 0.2, 0.9), true, r.size.y * 0.5)
		_caixa(r, COR_OURO, false, r.size.y * 0.5, 2.0)
		_texto(r.get_center() + Vector2(0, 6), texto, 19, Color("141b2e") if ativo else COR_TEXTO, ativo)

	## Faixa de passos embaixo do celular: chips ligados por setas.
	func _passos(nomes: Array, y: float) -> void:
		var tam := 19
		var larguras: Array[float] = []
		var total := 0.0
		for n in nomes:
			var l: float = fonte_negrito.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + 28.0
			larguras.append(l)
			total += l
		var vao := 30.0
		total += vao * (nomes.size() - 1)
		var x := (W - total) * 0.5
		for i in nomes.size():
			var r := Rect2(Vector2(x, y), Vector2(larguras[i], 36))
			_caixa(r, Color(COR_OURO, 0.16), true, 18.0)
			_caixa(r, COR_OURO, false, 18.0, 2.0)
			_texto(r.get_center() + Vector2(0, 7), nomes[i], tam, COR_OURO, true)
			x += larguras[i]
			if i < nomes.size() - 1:
				_seta(Vector2(x + 6, y + 18), Vector2(x + vao - 6, y + 18), COR_TEXTO, 2.0, 8.0)
			x += vao

	func _caixa(r: Rect2, cor: Color, cheia: bool, raio := 10.0, borda := 2.0) -> void:
		var e := StyleBoxFlat.new()
		e.bg_color = cor if cheia else Color(0, 0, 0, 0)
		e.set_corner_radius_all(int(raio))
		e.anti_aliasing = true
		if not cheia:
			e.border_color = cor
			e.set_border_width_all(int(borda))
			e.draw_center = false
		draw_style_box(e, r)

	## Ponta do dedo (círculo claro com sombra).
	func _dedo(c: Vector2) -> void:
		draw_circle(c + Vector2(3, 4), 17.0, Color(0, 0, 0, 0.35))
		draw_circle(c, 17.0, Color(1, 0.93, 0.85, 0.92))
		draw_arc(c, 17.0, 0.0, TAU, 32, Color(0.3, 0.25, 0.2, 0.6), 2.0)

	func _mira(c: Vector2) -> void:
		var cor := Color(1, 1, 1, 0.95)
		for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw_line(c + d * 5.0, c + d * 14.0, cor, 3.0)

	## Marcador no chão onde a bola vai cair (elipse dourada pulsando).
	func _marcador(c: Vector2, r: float) -> void:
		var pulso := 1.0 + 0.08 * sin(_t * 5.0)
		_elipse(c, Vector2(r, r * 0.42) * pulso, Color(COR_OURO, 0.35), true)
		_elipse(c, Vector2(r, r * 0.42) * pulso, COR_OURO, false)
		_elipse(c, Vector2(r, r * 0.42) * 0.45, COR_OURO, true)

	func _elipse(c: Vector2, raios: Vector2, cor: Color, cheia: bool) -> void:
		var pts := PackedVector2Array()
		for i in 33:
			var a := TAU * i / 32.0
			pts.append(c + Vector2(cos(a) * raios.x, sin(a) * raios.y))
		if cheia:
			draw_colored_polygon(pts, cor)
		else:
			draw_polyline(pts, cor, 3.0, true)

	func _atleta_cima(c: Vector2, cor: Color) -> void:
		draw_circle(c + Vector2(2, 3), 15.0, Color(0, 0, 0, 0.35))
		draw_circle(c, 15.0, cor)
		draw_arc(c, 15.0, 0.0, TAU, 32, COR_BRANCO, 3.0)

	## Boneco de lado: em pé ou no ar com o braço para cima.
	func _boneco(pe: Vector2, no_ar: bool) -> void:
		var cor := COR_NOS
		var quadril := pe + Vector2(0, -44)
		var ombro := quadril + Vector2(0, -38)
		var cabeca := ombro + Vector2(0, -16)
		if no_ar:
			draw_line(quadril, pe + Vector2(-14, -8), cor, 7.0)
			draw_line(quadril, pe + Vector2(10, -4), cor, 7.0)
			draw_line(ombro, ombro + Vector2(16, -40), cor, 6.0)
			draw_line(ombro, ombro + Vector2(-18, -20), cor, 6.0)
		else:
			draw_line(quadril, pe + Vector2(-10, 0), cor, 7.0)
			draw_line(quadril, pe + Vector2(12, 0), cor, 7.0)
			draw_line(ombro, ombro + Vector2(-14, 26), cor, 6.0)
			draw_line(ombro, ombro + Vector2(16, 22), cor, 6.0)
		draw_line(quadril, ombro, cor, 10.0)
		draw_circle(cabeca, 12.0, Color("e9c9a8"))

	func _estrela(c: Vector2, r: float, cor: Color) -> void:
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI * 0.5 + PI * i / 5.0
			var rr := r if i % 2 == 0 else r * 0.45
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, cor)

	func _chevron(c: Vector2, cor: Color) -> void:
		draw_polyline(PackedVector2Array([c + Vector2(-6, -10), c + Vector2(6, 0), c + Vector2(-6, 10)]),
			cor, 4.0)

	func _seta(a: Vector2, b: Vector2, cor: Color, largura: float, ponta := 14.0) -> void:
		var d := (b - a).normalized()
		var base := b - d * ponta
		draw_line(a, base, cor, largura)
		var n := Vector2(-d.y, d.x) * ponta * 0.6
		draw_colored_polygon(PackedVector2Array([b, base + n, base - n]), cor)

	func _tracejada(a: Vector2, b: Vector2, cor: Color, largura: float, passo: float) -> void:
		var total := a.distance_to(b)
		var d := (b - a) / maxf(total, 0.001)
		var s := 0.0
		while s < total:
			draw_line(a + d * s, a + d * minf(s + passo * 0.6, total), cor, largura)
			s += passo

	func _curva_tracejada(a: Vector2, controle: Vector2, b: Vector2, cor: Color) -> void:
		var anterior := a
		for i in range(1, 31):
			var k := i / 30.0
			var p := a.lerp(controle, k).lerp(controle.lerp(b, k), k)
			if i % 2 == 1:
				draw_line(anterior, p, cor, 3.0)
			anterior = p

	## alinhar: 0 = centro, 1 = direita (pos é o fim), -1 = esquerda (pos é o começo).
	func _texto(pos: Vector2, texto: String, tam: int, cor: Color, negrito := false,
			alinhar := 0) -> void:
		var fonte: Font = fonte_negrito if negrito and fonte_negrito else ThemeDB.fallback_font
		var largura := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		var x := pos.x - largura * (0.5 + 0.5 * alinhar)
		draw_string(fonte, Vector2(x, pos.y), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)
