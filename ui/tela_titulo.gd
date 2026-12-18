## Menu principal: escolher posição no 4x4 e dificuldade, e começar a partida.
extends Control

const COR_FUNDO := Color("141b2e")
const COR_OURO := Color("d9b45a")
const COR_TEXTO := Color("c9cfe0")
const POSICOES := ["Levantador", "Ponta esquerda", "Ponta direita", "Líbero"]
const DIFICULDADES := ["Iniciante", "Intermediário", "Avançado"]
## Onde fica guardado se o "COMO JOGAR" já apareceu sozinho uma vez.
const ARQUIVO_CONFIG := "user://config.cfg"

var _botoes_pos: Array[Button] = []
var _botoes_dif: Array[Button] = []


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
	coluna.add_theme_constant_override("separation", 14)
	add_child(coluna)

	coluna.add_child(_rotulo("VolleyTrainner", 64, COR_OURO))
	var versao := "v" + str(ProjectSettings.get_setting("application/config/version"))
	coluna.add_child(_rotulo("treino de vôlei em primeira pessoa · " + versao, 22, COR_TEXTO))
	coluna.add_child(_rotulo("Sua posição no 4x4", 22, COR_TEXTO))
	coluna.add_child(_linha(POSICOES, _botoes_pos, _escolher_posicao))
	coluna.add_child(_rotulo("Dificuldade dos bots", 22, COR_TEXTO))
	coluna.add_child(_linha(DIFICULDADES, _botoes_dif, _escolher_dificuldade))
	var acoes := HBoxContainer.new()
	acoes.alignment = BoxContainer.ALIGNMENT_CENTER
	acoes.add_theme_constant_override("separation", 16)
	var jogar := _botao("  JOGAR 4x4  ", 34)
	jogar.pressed.connect(_jogar)
	acoes.add_child(jogar)
	var como := _botao("  COMO JOGAR  ", 34)
	_pintar(como, false)
	como.pressed.connect(_abrir_como_jogar)
	acoes.add_child(como)
	var assistir := _botao("  ASSISTIR  ", 34)
	_pintar(assistir, false)
	assistir.pressed.connect(_assistir)
	acoes.add_child(assistir)
	coluna.add_child(acoes)
	Sessao.carregar_preferencias()
	_botao_ajudas = _botao("", 24)
	_botao_ajudas.pressed.connect(_alternar_ajudas)
	coluna.add_child(_botao_ajudas)
	_atualizar_ajudas()
	_atualizar()
	# Na primeira vez que o jogo é aberto, mostra o "COMO JOGAR" sozinho.
	var cfg := ConfigFile.new()
	cfg.load(ARQUIVO_CONFIG)  # se ainda não existe, começa vazio
	if not cfg.get_value("tutorial", "como_jogar_visto", false):
		cfg.set_value("tutorial", "como_jogar_visto", true)
		cfg.save(ARQUIVO_CONFIG)
		_abrir_como_jogar()


var _botao_ajudas: Button


func _jogar() -> void:
	Sessao.modo_assistir = false
	Sessao.autojogo = false
	get_tree().change_scene_to_file("res://scenes/jogo.tscn")


## Modo "Assistir": os bots jogam sozinhos e você voa com uma câmera livre.
func _assistir() -> void:
	Sessao.modo_assistir = true
	Sessao.autojogo = true
	get_tree().change_scene_to_file("res://scenes/assistir.tscn")


## Liga/desliga o anel do tempo e os marcadores (fica salvo no aparelho).
func _alternar_ajudas() -> void:
	Sessao.ajudas_visuais = not Sessao.ajudas_visuais
	Sessao.salvar_preferencias()
	_atualizar_ajudas()


func _atualizar_ajudas() -> void:
	_botao_ajudas.text = "  Ajudas visuais (anel do tempo e marcadores): %s  " % (
		"LIGADAS" if Sessao.ajudas_visuais else "DESLIGADAS")
	_pintar(_botao_ajudas, Sessao.ajudas_visuais)


func _abrir_como_jogar() -> void:
	var tela := TelaComoJogar.new()
	tela.fechar.connect(tela.queue_free)
	add_child(tela)


func _linha(nomes: Array, lista: Array[Button], acao: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	for i in nomes.size():
		var b := _botao(nomes[i], 22)
		b.pressed.connect(acao.bind(i))
		lista.append(b)
		h.add_child(b)
	return h


func _escolher_posicao(i: int) -> void:
	Sessao.papel_jogador = i
	_atualizar()


func _escolher_dificuldade(i: int) -> void:
	Sessao.dificuldade = i
	_atualizar()


func _atualizar() -> void:
	for i in _botoes_pos.size():
		_pintar(_botoes_pos[i], i == Sessao.papel_jogador)
	for i in _botoes_dif.size():
		_pintar(_botoes_dif[i], i == Sessao.dificuldade)


func _pintar(b: Button, ativo: bool) -> void:
	var e := StyleBoxFlat.new()
	e.bg_color = COR_OURO if ativo else Color(0.16, 0.2, 0.32)
	e.set_corner_radius_all(10)
	e.set_content_margin_all(12)
	for s in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(s, e)
	b.add_theme_color_override("font_color", COR_FUNDO if ativo else COR_TEXTO)
	b.add_theme_color_override("font_hover_color", COR_FUNDO if ativo else Color.WHITE)


func _botao(texto: String, tamanho: int) -> Button:
	var b := Button.new()
	b.text = texto
	b.add_theme_font_size_override("font_size", tamanho)
	_pintar(b, true)
	return b


func _rotulo(texto: String, tamanho: int, cor: Color) -> Label:
	var r := Label.new()
	r.text = texto
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_theme_font_size_override("font_size", tamanho)
	r.add_theme_color_override("font_color", cor)
	return r
