## Tela de fim de partida: resultado, números por fundamento, timing do salto,
## recepção A/B/C, comparação entre os times e o ponto mais fraco com treino sugerido.
## Montada em código para tela de celular deitado (base 1280×720, cresce com "expand").
class_name TelaResumo
extends Control

signal jogar_de_novo
signal menu

const COR_FUNDO := Color("141b2e")
const COR_CARTAO := Color("1b2440")
const COR_BORDA := Color("2a3558")
const COR_OURO := Color("d9b45a")
const COR_TEXTO := Color("c9cfe0")
const COR_FRACO := Color("8c95b3")
const COR_MEDIO := Color("7f9ad6")
const COR_RUIM := Color("d98b7a")
const COR_VAZIO := Color("2a3354")
const COR_BRANCO := Color("f2f4fa")

const FONTE_TITULO := 46
const FONTE_PLACAR := 44
const FONTE_SECAO := 15
const FONTE_NOME := 20
const FONTE_VALOR := 24
const FONTE_LEGENDA := 13
const FONTE_DETALHE := 15
const FONTE_BOTAO := 22
const MARGEM_H := 32
const MARGEM_V := 20
const ESPACO := 14
const RAIO := 10
const PADDING_CARTAO := 14
const LARGURA_NOME := 150
const LARGURA_VALOR := 110
const LARGURA_BARRA := 110
const ALTURA_BARRA := 10
const PROPORCAO_TABELA := 1.6
## Nota (valor/meta) a partir da qual o indicador fica "médio" (azul) em vez de "ruim".
const NOTA_MEDIA := 0.7
## Escala do timing: o indicador vai de −LIMITE (cedo) a +LIMITE (atrasado).
const LIMITE_TIMING_MS := 200.0
const SEM_DADO := "—"
const ABREV_DESTINO := {"esquerda": "esq", "meio": "meio", "direita": "dir", "fundo": "fundo"}
const NOMES_MOMENTO := {"recepcao": "recepção", "defesa": "defesa", "cobertura": "cobertura"}

## Linhas da tabela: [chave do resumo, nome mostrado, chave da nota no diagnóstico].
const LINHAS := [
	["saque", "Saque", "saque"], ["recepcao", "Recepção", "recepcao"],
	["levantamento", "Levantamento", "levantamento"], ["ataque", "Ataque", "ataque"],
	["bloqueio", "Bloqueio", "timing_bloqueio"], ["defesa", "Defesa", "defesa"],
	["leitura", "Leitura", "leitura"], ["posicionamento", "Posição", "posicionamento"],
]

var config := ConfigEstatisticas.new()
var _notas := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## resumo_times = {"nosso": resumo_time(...), "adversario": resumo_time(...)}.
func mostrar(resumo_jogador: Dictionary, resumo_times: Dictionary, placar_texto: String,
		venceu: bool, ponto_fraco: Dictionary) -> void:
	for filho in get_children():
		filho.queue_free()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_notas = {}
	for a in DiagnosticoEstatisticas.avaliar(resumo_jogador, config):
		_notas[a["fundamento"]] = a["nota"]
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
	var coluna := _vbox(ESPACO)
	margem.add_child(coluna)
	coluna.add_child(_cabecalho(placar_texto, venceu))
	coluna.add_child(_corpo(resumo_jogador, ponto_fraco))
	coluna.add_child(_rodape(resumo_times))


# ---------------- Cabeçalho ----------------

func _cabecalho(placar_texto: String, venceu: bool) -> Control:
	var h := HBoxContainer.new()
	var titulos := _vbox(0)
	titulos.add_child(_rotulo("VITÓRIA!" if venceu else "DERROTA", FONTE_TITULO,
		COR_OURO if venceu else COR_TEXTO))
	titulos.add_child(_rotulo("Resumo da partida · seus números e do time", FONTE_DETALHE, COR_FRACO))
	h.add_child(titulos)
	h.add_child(_espacador())
	var placar := _vbox(0)
	placar.add_child(_rotulo("PLACAR", FONTE_SECAO, COR_FRACO, HORIZONTAL_ALIGNMENT_RIGHT))
	placar.add_child(_rotulo(placar_texto, FONTE_PLACAR, COR_BRANCO, HORIZONTAL_ALIGNMENT_RIGHT))
	h.add_child(placar)
	return h


# ---------------- Corpo ----------------

func _corpo(r: Dictionary, ponto_fraco: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", ESPACO)
	var tabela := _tabela(r)
	tabela.size_flags_stretch_ratio = PROPORCAO_TABELA
	h.add_child(tabela)
	var direita := _vbox(ESPACO)
	direita.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	direita.add_child(_cartao_timing(r["timing"]))
	direita.add_child(_cartao_recepcao(r["recepcao"]))
	var fraco := _cartao_ponto_fraco(ponto_fraco)
	fraco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	direita.add_child(fraco)
	h.add_child(direita)
	return h


func _tabela(r: Dictionary) -> Control:
	var cartao := _cartao("SEUS NÚMEROS POR FUNDAMENTO")
	cartao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grade := GridContainer.new()
	grade.columns = 4
	grade.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grade.add_theme_constant_override("h_separation", ESPACO)
	grade.add_theme_constant_override("v_separation", 2)
	_conteudo(cartao).add_child(grade)
	for linha in LINHAS:
		var celulas := _celulas_fundamento(linha[0], r)
		_adicionar_linha(grade, linha[1], celulas, _notas.get(linha[2], -1.0))
	return cartao


## Uma linha da tabela: nome | valor principal + legenda | detalhes | indicador.
func _adicionar_linha(grade: GridContainer, nome: String, c: Array, nota: float) -> void:
	var tem_dado: bool = c[0] != SEM_DADO
	var n := _rotulo(nome, FONTE_NOME, COR_BRANCO if tem_dado else COR_FRACO)
	n.custom_minimum_size.x = LARGURA_NOME
	n.size_flags_vertical = Control.SIZE_EXPAND_FILL
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	grade.add_child(n)
	var valor := _vbox(-4)
	valor.custom_minimum_size.x = LARGURA_VALOR
	valor.alignment = BoxContainer.ALIGNMENT_CENTER
	valor.add_child(_rotulo(c[0], FONTE_VALOR, COR_OURO if tem_dado else COR_FRACO))
	valor.add_child(_rotulo(c[1], FONTE_LEGENDA, COR_FRACO))
	grade.add_child(valor)
	var det := _rotulo(c[2], FONTE_DETALHE, COR_TEXTO if tem_dado else COR_FRACO)
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	det.size_flags_vertical = Control.SIZE_EXPAND_FILL
	det.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	det.clip_text = true
	grade.add_child(det)
	var barra := Barra.new()
	barra.fracao = clampf(nota, 0.0, 1.0) if nota >= 0.0 else 0.0
	barra.cor = _cor_nota(nota)
	barra.custom_minimum_size = Vector2(LARGURA_BARRA, ALTURA_BARRA)
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grade.add_child(barra)


## "4 bolas · esq 2 · fundo 2 · 1 falta" (só destinos usados; falta = condução/dois toques).
func _texto_levantamento(d: Dictionary) -> String:
	var partes: Array = [_qtd(d["tentativas"], "bola")]
	for nome in Estatisticas.NOMES_DESTINO:
		if d["destinos"][nome] > 0:
			partes.append("%s %d" % [ABREV_DESTINO.get(nome, nome), d["destinos"][nome]])
	if d["faltas"] > 0:
		partes.append(_qtd(d["faltas"], "falta"))
	return " · ".join(partes)


## "recepção 1,0 m · defesa 1,8 m" (só os momentos medidos).
func _texto_posicao(d: Dictionary) -> String:
	var partes: Array = []
	for nome in Estatisticas.NOMES_MOMENTO:
		if d[nome]["n"] > 0:
			partes.append("%s %s" % [NOMES_MOMENTO.get(nome, nome), _metros(d[nome])])
	return " · ".join(partes)


## [valor principal, legenda, detalhes] de cada fundamento.
func _celulas_fundamento(chave: String, r: Dictionary) -> Array:
	var d: Dictionary = r[chave]
	match chave:
		"saque":
			if d["tentativas"] == 0:
				return _sem_dado("nenhum saque")
			return [_sinal_pct(d["eficiencia"]), "eficiência", "%s · %s · %s" % [
				_qtd(d["tentativas"], "saque"), _qtd(d["aces"], "ace"), _qtd(d["erros"], "erro")]]
		"recepcao":
			if d["total"] == 0:
				return _sem_dado("nenhuma recepção")
			return [Metricas.formatar(d["media"]), "média (0 a 3)", "%s · %s perfeitas · %s" % [
				_qtd(d["total"], "passe"), Metricas.porcentagem(d["perfeita"]),
				_qtd(d[Estatisticas.RECEPCAO_ERRO], "ace sofrido", "aces sofridos")]]
		"levantamento":
			if d["tentativas"] == 0:
				return _sem_dado("nenhum levantamento")
			return [Metricas.porcentagem(d["virou_ataque"]), "viraram ataque", _texto_levantamento(d)]
		"ataque":
			if d["tentativas"] == 0:
				return _sem_dado("nenhum ataque")
			return [Metricas.porcentagem(d["aproveitamento"]), "aproveitamento",
				"%s · %s · %s · efic. %s" % [_qtd(d["tentativas"], "ataque"),
				_qtd(d["pontos"], "ponto"), _qtd(d["erros"], "erro"), _sinal_pct(d["eficiencia"])]]
		"bloqueio":
			if d["toques"] + d["erros"] == 0:
				return _sem_dado("nenhum toque no bloqueio")
			return [str(d["pontos"]), "ponto" if d["pontos"] == 1 else "pontos", "%s · %s" % [
				_qtd(d["amortecidos"], "amortecida", "amortecidas"), _qtd(d["erros"], "erro")]]
		"defesa":
			if d["tentadas"] == 0:
				return _sem_dado("nenhuma defesa")
			return [Metricas.porcentagem(d["aproveitamento"]), "defendidas", "%d de %d · %s" % [
				d["sucesso"], d["tentadas"], _qtd(d["peixinhos"], "peixinho")]]
		"leitura":
			if d["total"] == 0:
				return _sem_dado("nenhuma leitura")
			return [Metricas.porcentagem(d["aproveitamento"]), "leu certo",
				"%d de %d ataques adversários" % [d["acertos"], d["total"]]]
		"posicionamento":
			var g: Dictionary = d["geral"]
			if g["n"] == 0:
				return _sem_dado("sem medições")
			return [Metricas.formatar(g["media_m"]) + " m", "longe do ideal", _texto_posicao(d)]
	return _sem_dado("")


# ---------------- Coluna da direita ----------------

func _cartao_timing(t: Dictionary) -> Control:
	var cartao := _cartao("TIMING DO SALTO")
	var c := _conteudo(cartao)
	for nome in ["ataque", "bloqueio"]:
		var dados: Dictionary = t[nome]
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", ESPACO)
		var rot := _rotulo(nome.capitalize(), FONTE_DETALHE, COR_TEXTO)
		rot.custom_minimum_size.x = LARGURA_VALOR - ESPACO
		linha.add_child(rot)
		var escala := EscalaTiming.new()
		escala.tem_valor = dados["n"] > 0
		escala.valor = clampf(dados["media_ms"] / LIMITE_TIMING_MS, -1.0, 1.0)
		escala.zona = config.timing_no_tempo_ms / LIMITE_TIMING_MS
		escala.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		escala.custom_minimum_size.y = FONTE_NOME
		linha.add_child(escala)
		var texto := SEM_DADO
		if dados["n"] > 0:
			texto = DiagnosticoEstatisticas.texto_timing(dados["media_ms"], config)
		var v := _rotulo(texto, FONTE_DETALHE, COR_OURO if dados["n"] > 0 else COR_FRACO,
			HORIZONTAL_ALIGNMENT_RIGHT)
		v.custom_minimum_size.x = LARGURA_VALOR + ESPACO
		linha.add_child(v)
		c.add_child(linha)
	var legenda := HBoxContainer.new()
	legenda.add_child(_rotulo("◂ cedo", FONTE_LEGENDA, COR_FRACO))
	legenda.add_child(_espacador())
	legenda.add_child(_rotulo("atrasado ▸", FONTE_LEGENDA, COR_FRACO))
	c.add_child(legenda)
	return cartao


func _cartao_recepcao(rec: Dictionary) -> Control:
	var cartao := _cartao("RECEPÇÃO  A · B · C")
	var c := _conteudo(cartao)
	var notas := ["A", "B", "C", Estatisticas.RECEPCAO_ERRO]
	var cores := [COR_OURO, COR_MEDIO, COR_FRACO, COR_RUIM]
	var barra := BarraSegmentada.new()
	barra.custom_minimum_size.y = FONTE_NOME
	for i in notas.size():
		barra.valores.append(float(rec[notas[i]]))
		barra.cores.append(cores[i])
	c.add_child(barra)
	var legenda := HBoxContainer.new()
	legenda.add_theme_constant_override("separation", ESPACO)
	var nomes := ["A perfeita", "B jogável", "C ruim", "Ace sofrido"]
	for i in notas.size():
		legenda.add_child(_item_legenda("%s %d" % [nomes[i], rec[notas[i]]], cores[i]))
	c.add_child(legenda)
	return cartao


func _cartao_ponto_fraco(pf: Dictionary) -> Control:
	var cartao := _cartao("PONTO MAIS FRACO", COR_OURO)
	var c := _conteudo(cartao)
	var texto := _rotulo(str(pf.get("texto", "")), FONTE_DETALHE + 2, COR_BRANCO)
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.add_child(texto)
	if str(pf.get("fundamento", "")) != "":
		c.add_child(_linha_meta(float(pf.get("nota", 0.0))))
	var treino := HBoxContainer.new()
	treino.add_theme_constant_override("separation", ESPACO / 2)
	treino.add_child(_rotulo("Treino sugerido:", FONTE_DETALHE, COR_FRACO))
	treino.add_child(_rotulo(str(pf.get("treino_sugerido", "")), FONTE_DETALHE, COR_OURO))
	c.add_child(treino)
	return cartao


## Barra "quanto da meta você atingiu" no cartão do ponto fraco.
func _linha_meta(nota: float) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", ESPACO)
	var barra := Barra.new()
	barra.fracao = clampf(nota, 0.0, 1.0)
	barra.cor = _cor_nota(nota)
	barra.custom_minimum_size.y = ALTURA_BARRA
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(barra)
	h.add_child(_rotulo("%s da meta" % Metricas.porcentagem(minf(nota, 1.0)), FONTE_DETALHE, COR_TEXTO))
	return h


# ---------------- Rodapé ----------------

func _rodape(times: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", ESPACO)
	var cmp := _comparacao_times(times)
	cmp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(cmp)
	var botoes := _vbox(ESPACO / 2)
	botoes.alignment = BoxContainer.ALIGNMENT_CENTER
	var jogar := _botao("JOGAR DE NOVO", true)
	jogar.pressed.connect(func() -> void: jogar_de_novo.emit())
	botoes.add_child(jogar)
	var voltar := _botao("MENU", false)
	voltar.pressed.connect(func() -> void: menu.emit())
	botoes.add_child(voltar)
	h.add_child(botoes)
	return h


func _comparacao_times(times: Dictionary) -> Control:
	var cartao := _cartao("SEU TIME  ×  ADVERSÁRIO")
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", ESPACO)
	_conteudo(cartao).add_child(linha)
	var n: Dictionary = times.get("nosso", {})
	var a: Dictionary = times.get("adversario", {})
	if n.is_empty() or a.is_empty():
		linha.add_child(_rotulo(SEM_DADO, FONTE_NOME, COR_FRACO))
		return cartao
	var itens := [
		["Aces", str(n["saque"]["aces"]), str(a["saque"]["aces"]), n["saque"]["aces"] - a["saque"]["aces"]],
		["Pontos de ataque", str(n["ataque"]["pontos"]), str(a["ataque"]["pontos"]),
			n["ataque"]["pontos"] - a["ataque"]["pontos"]],
		["Bloqueios", str(n["bloqueio"]["pontos"]), str(a["bloqueio"]["pontos"]),
			n["bloqueio"]["pontos"] - a["bloqueio"]["pontos"]],
		["Recepção", Metricas.formatar(n["recepcao"]["media"]), Metricas.formatar(a["recepcao"]["media"]),
			n["recepcao"]["media"] - a["recepcao"]["media"]],
		["Erros", str(_erros_time(n)), str(_erros_time(a)), _erros_time(a) - _erros_time(n)],
	]
	for it in itens:
		linha.add_child(_item_comparacao(it[0], it[1], it[2], it[3]))
	return cartao


## Erros que deram ponto ao adversário (saque, ataque e bloqueio).
func _erros_time(t: Dictionary) -> int:
	return t["saque"]["erros"] + t["ataque"]["erros"] + t["bloqueio"]["erros"]


## vantagem > 0 = seu time foi melhor (o seu número fica dourado).
func _item_comparacao(nome: String, nosso: String, deles: String, vantagem: float) -> Control:
	var v := _vbox(-2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_rotulo(nome, FONTE_LEGENDA, COR_FRACO, HORIZONTAL_ALIGNMENT_CENTER))
	var nums := HBoxContainer.new()
	nums.alignment = BoxContainer.ALIGNMENT_CENTER
	nums.add_theme_constant_override("separation", ESPACO / 2)
	nums.add_child(_rotulo(nosso, FONTE_NOME, COR_OURO if vantagem > 0 else COR_BRANCO))
	nums.add_child(_rotulo("×", FONTE_DETALHE, COR_FRACO))
	nums.add_child(_rotulo(deles, FONTE_NOME, COR_TEXTO if vantagem > 0 else COR_BRANCO))
	v.add_child(nums)
	return v


# ---------------- Peças pequenas ----------------

func _cartao(titulo: String, borda := COR_BORDA) -> PanelContainer:
	var p := PanelContainer.new()
	var e := StyleBoxFlat.new()
	e.bg_color = COR_CARTAO
	e.border_color = borda
	e.set_border_width_all(1 if borda == COR_BORDA else 2)
	e.set_corner_radius_all(RAIO)
	e.set_content_margin_all(PADDING_CARTAO)
	p.add_theme_stylebox_override("panel", e)
	var v := _vbox(ESPACO / 2)
	v.name = "Conteudo"
	v.add_child(_rotulo(titulo, FONTE_SECAO, COR_OURO if borda != COR_BORDA else COR_FRACO))
	p.add_child(v)
	return p


func _conteudo(cartao: PanelContainer) -> VBoxContainer:
	return cartao.get_node("Conteudo")


func _item_legenda(texto: String, cor: Color) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	var q := ColorRect.new()
	q.color = cor
	q.custom_minimum_size = Vector2(ALTURA_BARRA, ALTURA_BARRA)
	q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(q)
	h.add_child(_rotulo(texto, FONTE_LEGENDA, COR_TEXTO))
	return h


func _botao(texto: String, principal: bool) -> Button:
	var b := Button.new()
	b.text = texto
	b.add_theme_font_size_override("font_size", FONTE_BOTAO if principal else FONTE_DETALHE + 3)
	for estado in ["normal", "hover", "pressed", "focus"]:
		var e := StyleBoxFlat.new()
		e.bg_color = COR_OURO if principal else COR_CARTAO
		e.border_color = COR_OURO
		e.set_border_width_all(0 if principal else 2)
		e.set_corner_radius_all(RAIO)
		e.content_margin_left = PADDING_CARTAO * 2
		e.content_margin_right = PADDING_CARTAO * 2
		e.content_margin_top = PADDING_CARTAO / 2
		e.content_margin_bottom = PADDING_CARTAO / 2
		if estado == "pressed":
			e.bg_color = e.bg_color.darkened(0.15)
		b.add_theme_stylebox_override(estado, e)
	var cor_texto := COR_FUNDO if principal else COR_OURO
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, cor_texto)
	return b


func _rotulo(texto: String, tamanho: int, cor: Color,
		alinhamento := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var r := Label.new()
	r.text = texto
	r.horizontal_alignment = alinhamento
	r.add_theme_font_size_override("font_size", tamanho)
	r.add_theme_color_override("font_color", cor)
	return r


func _vbox(separacao: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separacao)
	return v


func _espacador() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


func _cor_nota(nota: float) -> Color:
	if nota < 0.0:
		return COR_VAZIO
	if nota >= 1.0:
		return COR_OURO
	return COR_MEDIO if nota >= NOTA_MEDIA else COR_RUIM


func _sem_dado(detalhe: String) -> Array:
	return [SEM_DADO, "", detalhe]


## "1 erro" / "3 erros".
func _qtd(n: int, singular: String, plural := "") -> String:
	if plural == "":
		plural = singular + "s"
	return "%d %s" % [n, singular if n == 1 else plural]


## Eficiência com sinal: +25% / −10%.
func _sinal_pct(fracao: float) -> String:
	var p := roundi(fracao * 100.0)
	return ("+%d%%" % p) if p > 0 else ("−%d%%" % -p if p < 0 else "0%")


func _metros(dados: Dictionary) -> String:
	return SEM_DADO if dados["n"] == 0 else Metricas.formatar(dados["media_m"]) + " m"


## Barra horizontal simples (fundo + preenchimento), cantos arredondados.
class Barra extends Control:
	var fracao := 0.0
	var cor := Color.WHITE

	func _draw() -> void:
		var raio := int(size.y / 2.0)
		draw_style_box(_caixa(COR_VAZIO, raio), Rect2(Vector2.ZERO, size))
		if fracao > 0.0:
			var w := maxf(size.x * fracao, size.y)
			draw_style_box(_caixa(cor, raio), Rect2(Vector2.ZERO, Vector2(w, size.y)))

	static func _caixa(c: Color, raio: int) -> StyleBoxFlat:
		var e := StyleBoxFlat.new()
		e.bg_color = c
		e.set_corner_radius_all(raio)
		return e


## Barra dividida em partes proporcionais (distribuição A/B/C/erro).
class BarraSegmentada extends Control:
	const VAO := 2.0
	var valores: Array[float] = []
	var cores: Array[Color] = []

	func _draw() -> void:
		var total := 0.0
		for v in valores:
			total += v
		if total <= 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), COR_VAZIO)
			return
		var x := 0.0
		for i in valores.size():
			var w := size.x * valores[i] / total
			if w > 0.0:
				draw_rect(Rect2(x, 0.0, maxf(w - VAO, 1.0), size.y), cores[i])
			x += w


## Régua do timing: centro = no tempo (faixa dourada), esquerda = cedo, direita = atrasado.
class EscalaTiming extends Control:
	const ESPESSURA := 4.0
	const RAIO_MARCA := 7.0
	var valor := 0.0  # −1 (muito cedo) a +1 (muito atrasado)
	var zona := 0.2  # meia largura da faixa "no tempo", na mesma escala
	var tem_valor := false

	func _draw() -> void:
		var meio := size / 2.0
		var y := meio.y - ESPESSURA / 2.0
		draw_rect(Rect2(0.0, y, size.x, ESPESSURA), COR_VAZIO)
		var zw := size.x / 2.0 * zona
		draw_rect(Rect2(meio.x - zw, y, zw * 2.0, ESPESSURA), Color(COR_OURO, 0.55))
		draw_rect(Rect2(meio.x - 1.0, meio.y - RAIO_MARCA, 2.0, RAIO_MARCA * 2.0), COR_FRACO)
		if tem_valor:
			var x := meio.x + valor * (size.x / 2.0 - RAIO_MARCA)
			var dentro := absf(valor) <= zona
			draw_circle(Vector2(x, meio.y), RAIO_MARCA, COR_OURO if dentro else COR_RUIM)
