## Tela TIMES: cartão de cada atleta dos dois times com papel, número, altura, humor (nome,
## cor e o que ele faz) e as barras dos atributos. Aparece no começo da partida e na pausa.
class_name TelaEscalacao
extends Control

signal fechar

const NOMES_PAPEL := ["LEVANTADOR", "PONTA ESQ.", "PONTA DIR.", "LÍBERO"]
const LARGURA_COLUNA := 590.0
const ALTURA_LISTA := 520.0
const LARGURA_BARRA := 92.0
const ALTURA_BARRA := 10.0

var modo: Modo4x4
## Texto do botão de fechar ("COMEÇAR" no começo da partida, "VOLTAR" na pausa).
var texto_botao := "VOLTAR"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # funciona com o jogo pausado
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(TemaUI.veu())
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var cartao := TemaUI.cartao(18)
	centro.add_child(cartao)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 10)
	cartao.add_child(coluna)
	coluna.add_child(TemaUI.titulo("TIMES", 40))
	var rolagem := ScrollContainer.new()
	rolagem.custom_minimum_size = Vector2(LARGURA_COLUNA * 2 + 24, ALTURA_LISTA)
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	coluna.add_child(rolagem)
	var times := HBoxContainer.new()
	times.add_theme_constant_override("separation", 24)
	rolagem.add_child(times)
	if modo != null:
		var lado_j := modo.jogador.lado
		times.add_child(_time("SEU TIME", lado_j, DesenhoChao.COR_OURO))
		times.add_child(_time("ADVERSÁRIO", -lado_j, DesenhoChao.COR_CORAL))
	var ok := TemaUI.botao("  %s  " % texto_botao, 26, true)
	ok.custom_minimum_size.x = 260
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func(): fechar.emit())
	coluna.add_child(ok)
	ok.grab_focus.call_deferred()


func _time(titulo: String, lado: int, cor: Color) -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = LARGURA_COLUNA
	v.add_theme_constant_override("separation", 8)
	v.add_child(TemaUI.rotulo(titulo, 24, cor))
	for a in modo.contexto.atletas_do_lado(lado):
		v.add_child(_cartao_atleta(a))
	return v


func _cartao_atleta(a: Atleta) -> Control:
	var p := a.perfil if a.perfil != null else PerfilAtleta.new()
	var humano: bool = a == modo.jogador and not modo.jogador.controlado_por_bot
	var painel := PanelContainer.new()
	var cor_humor := PerfilAtleta.cor_humor(p.humor)
	painel.add_theme_stylebox_override("panel", TemaUI.estilo(TemaUI.COR_FUNDO_2, cor_humor, 10))
	var m := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 10)
	painel.add_child(m)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 4)
	m.add_child(c)
	# Linha 1: papel, número, altura e o selo do humor.
	var l1 := HBoxContainer.new()
	l1.add_theme_constant_override("separation", 10)
	var papel: String = NOMES_PAPEL[modo.contexto.papel(a)]
	var numero: int = modo.corpos[a].aparencia.numero if modo.corpos.has(a) else 0
	var nome := "%s%s" % [papel, (" #%d" % numero) if numero > 0 else ""]
	if humano:
		nome += " (VOCÊ)"
	var r := TemaUI.rotulo(nome, 20, TemaUI.COR_TEXTO, false)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l1.add_child(r)
	l1.add_child(TemaUI.rotulo(("%.2f m" % a.config.altura).replace(".", ","), 18, PerfilAtleta.CORES_ATRIBUTO["altura"]))
	var selo := TemaUI.rotulo(" %s " % PerfilAtleta.nome_humor(p.humor), 18, TemaUI.COR_FUNDO_2)
	var fundo_selo := PanelContainer.new()
	fundo_selo.add_theme_stylebox_override("panel", TemaUI.estilo(cor_humor, Color.TRANSPARENT, 8))
	fundo_selo.add_child(selo)
	l1.add_child(fundo_selo)
	c.add_child(l1)
	# Linha 2: o que o humor faz.
	var d := TemaUI.rotulo(PerfilAtleta.descricao_humor(p.humor), 16, cor_humor.lerp(TemaUI.COR_TEXTO, 0.4), false)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(d)
	# Linha 3: barras dos atributos.
	var l3 := HBoxContainer.new()
	l3.add_theme_constant_override("separation", 12)
	for k in PerfilAtleta.ATRIBUTOS:
		l3.add_child(_barra(PerfilAtleta.NOMES_ATRIBUTO[k], float(p.get(k)), PerfilAtleta.CORES_ATRIBUTO[k]))
	c.add_child(l3)
	return painel


func _barra(nome: String, valor: float, cor: Color) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(TemaUI.rotulo(nome, 13, cor, false))
	var b := _Barra.new()
	b.valor = valor
	b.cor = cor
	b.custom_minimum_size = Vector2(LARGURA_BARRA, ALTURA_BARRA)
	v.add_child(b)
	return v


class _Barra extends Control:
	var valor := 0.5
	var cor := Color.WHITE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(valor, 0.0, 1.0), size.y)), cor)
