## Menu principal: escolher posição no 4x4 e dificuldade, começar a partida, assistir os bots,
## ver o "como jogar" e abrir as CONFIGURAÇÕES.
extends Control

const POSICOES := ["Levantador", "Ponta esquerda", "Ponta direita", "Líbero"]
const DIFICULDADES := ["Iniciante", "Intermediário", "Avançado"]
## Onde fica guardado se o "COMO JOGAR" já apareceu sozinho uma vez.
const ARQUIVO_CONFIG := "user://config.cfg"
## Faixa de quadra desenhada no fundo (proporções da tela).
const ALTURA_REDE := 0.62
const COR_LINHA_FUNDO := Color(0.85, 0.7, 0.35, 0.12)

var _botoes_pos: Array[Button] = []
var _botoes_dif: Array[Button] = []
var _botoes_sets: Array[Button] = []
var _sobreposta: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Sessao.carregar_preferencias()
	add_child(TemaUI.fundo_degrade())
	var desenho := _FundoQuadra.new()
	desenho.set_anchors_preset(Control.PRESET_FULL_RECT)
	desenho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(desenho)

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 10)
	centro.add_child(coluna)

	coluna.add_child(TemaUI.titulo("VolleyTrainner", 60))
	var versao := "v" + str(ProjectSettings.get_setting("application/config/version"))
	coluna.add_child(TemaUI.rotulo("vôlei 4x4 em primeira pessoa · " + versao, 22, TemaUI.COR_FRACO))

	var cartao := TemaUI.cartao(22)
	coluna.add_child(cartao)
	var escolhas := VBoxContainer.new()
	escolhas.add_theme_constant_override("separation", 10)
	cartao.add_child(escolhas)
	escolhas.add_child(TemaUI.rotulo("SUA POSIÇÃO", 20, TemaUI.COR_OURO))
	escolhas.add_child(_linha(POSICOES, _botoes_pos, _escolher_posicao))
	escolhas.add_child(TemaUI.rotulo("DIFICULDADE DOS BOTS", 20, TemaUI.COR_OURO))
	escolhas.add_child(_linha(DIFICULDADES, _botoes_dif, _escolher_dificuldade))
	escolhas.add_child(TemaUI.rotulo("TAMANHO DA PARTIDA", 20, TemaUI.COR_OURO))
	escolhas.add_child(_linha(Sessao.NOMES_SETS, _botoes_sets, _escolher_sets))

	var jogar := TemaUI.botao("JOGAR 4x4", 38, true)
	jogar.custom_minimum_size.y = 72
	jogar.pressed.connect(_jogar)
	coluna.add_child(jogar)
	var acoes := HBoxContainer.new()
	acoes.alignment = BoxContainer.ALIGNMENT_CENTER
	acoes.add_theme_constant_override("separation", 12)
	for item in [["MEU ATLETA", _abrir_meu_atleta], ["COMO JOGAR", _abrir_como_jogar], ["ASSISTIR", _assistir],
			["CONFIGURAÇÕES", _abrir_configuracoes]]:
		var b := TemaUI.botao(item[0], 22)
		b.custom_minimum_size.x = 210
		b.pressed.connect(item[1])
		acoes.add_child(b)
	coluna.add_child(acoes)
	_atualizar()
	jogar.grab_focus.call_deferred()
	# Na primeira vez que o jogo é aberto, mostra o "COMO JOGAR" sozinho.
	var cfg := ConfigFile.new()
	cfg.load(ARQUIVO_CONFIG)  # se ainda não existe, começa vazio
	if not cfg.get_value("tutorial", "como_jogar_visto", false):
		cfg.set_value("tutorial", "como_jogar_visto", true)
		cfg.save(ARQUIVO_CONFIG)
		_abrir_como_jogar()


func _jogar() -> void:
	Sessao.semente_partida = randi() % 1000000 + 1  # times novos a cada partida
	Sessao.modo_assistir = false
	Sessao.autojogo = false
	get_tree().change_scene_to_file("res://scenes/jogo.tscn")


## Modo "Assistir": os bots jogam sozinhos e você voa com uma câmera livre.
func _assistir() -> void:
	Sessao.semente_partida = randi() % 1000000 + 1
	Sessao.modo_assistir = true
	Sessao.autojogo = true
	get_tree().change_scene_to_file("res://scenes/assistir.tscn")


func _abrir_como_jogar() -> void:
	var tela := TelaComoJogar.new()
	tela.fechar.connect(_fechar_sobreposta)
	_abrir(tela)


func _abrir_configuracoes() -> void:
	var tela := TelaConfiguracoes.new()
	tela.fechar.connect(_fechar_sobreposta)
	_abrir(tela)


## Atributos do atleta do jogador (aba MEU ATLETA das configurações).
func _abrir_meu_atleta() -> void:
	var tela := TelaConfiguracoes.new()
	tela.aba_inicial = TelaConfiguracoes.ABA_ATLETA
	tela.fechar.connect(_fechar_sobreposta)
	_abrir(tela)


func _abrir(tela: Control) -> void:
	_fechar_sobreposta()
	_sobreposta = tela
	add_child(tela)


func _fechar_sobreposta() -> void:
	if is_instance_valid(_sobreposta):
		if _sobreposta is TelaConfiguracoes:
			Sessao.salvar_preferencias()
		_sobreposta.queue_free()
	_sobreposta = null


## Botão "voltar" do Android / Esc: fecha a tela aberta; no menu, sai do jogo.
func _voltar() -> void:
	if is_instance_valid(_sobreposta):
		_fechar_sobreposta()
	else:
		get_tree().quit()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_voltar()


func _notification(o: int) -> void:
	if o == NOTIFICATION_WM_GO_BACK_REQUEST:
		_voltar()


func _linha(nomes: Array, lista: Array[Button], acao: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	for i in nomes.size():
		var b := TemaUI.botao(nomes[i], 22)
		b.custom_minimum_size.x = 190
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


func _escolher_sets(i: int) -> void:
	Sessao.definir("sets_partida", i)
	Sessao.salvar_preferencias()
	_atualizar()


func _atualizar() -> void:
	for i in _botoes_pos.size():
		TemaUI.pintar(_botoes_pos[i], i == Sessao.papel_jogador)
	for i in _botoes_dif.size():
		TemaUI.pintar(_botoes_dif[i], i == Sessao.dificuldade)
	for i in _botoes_sets.size():
		TemaUI.pintar(_botoes_sets[i], Sessao.OPCOES_SETS[i] == Sessao.sets_partida)


## Desenho discreto de fundo: linha da rede com a malha e a quadra em perspectiva.
class _FundoQuadra extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var y_rede := h * ALTURA_REDE
		var cor := COR_LINHA_FUNDO
		# Quadra em perspectiva (trapézio) abaixo da rede.
		var topo_e := Vector2(w * 0.28, y_rede)
		var topo_d := Vector2(w * 0.72, y_rede)
		var base_e := Vector2(-w * 0.1, h)
		var base_d := Vector2(w * 1.1, h)
		draw_polyline([base_e, topo_e, topo_d, base_d], cor, 3.0)
		draw_line(Vector2(w * 0.18, lerpf(y_rede, h, 0.35)), Vector2(w * 0.82, lerpf(y_rede, h, 0.35)), cor, 2.0)
		# Rede: faixa de cima e malha.
		var alto := h * 0.12
		draw_line(Vector2(w * 0.22, y_rede - alto), Vector2(w * 0.78, y_rede - alto), cor * Color(1, 1, 1, 2.0), 4.0)
		for i in 23:
			var x := lerpf(w * 0.22, w * 0.78, i / 22.0)
			draw_line(Vector2(x, y_rede - alto), Vector2(x, y_rede), cor, 1.0)
		for k in 4:
			var y := lerpf(y_rede - alto, y_rede, k / 3.0)
			draw_line(Vector2(w * 0.22, y), Vector2(w * 0.78, y), cor, 1.0)
