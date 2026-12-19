## Tela de CONFIGURAÇÕES (abre no menu principal e na pausa). Quatro abas — Gráficos, Câmera,
## Som e Controles — com chaves liga/desliga, barras e escolhas. Cada mudança vale na hora
## (sinal `mudou`) e tudo é salvo no aparelho ao fechar.
class_name TelaConfiguracoes
extends Control

signal fechar
## Uma preferência mudou (chave de `Sessao.CHAVES`): quem está jogando aplica na hora.
signal mudou(chave: String)

const ABAS := ["GRÁFICOS", "CÂMERA", "SOM", "CONTROLES"]
## Linhas de cada aba: [chave, rótulo, tipo, extra]. Tipos: "chave" (liga/desliga),
## "barra" ([mín, máx, passo]) e "opcoes" (lista de nomes).
const LINHAS := [
	[
		["qualidade", "Qualidade gráfica", "opcoes", Sessao.NOMES_QUALIDADE],
		["efeitos_visuais", "Efeitos de jogada (ondas, faíscas, confete)", "chave", null],
		["ajudas_visuais", "Ajudas visuais (anel do tempo, onde a bola cai)", "chave", null],
		["mostrar_fps", "Mostrar quadros por segundo (FPS)", "chave", null],
	],
	[
		["tremor_camera", "Tremor da câmera nas batidas fortes", "chave", null],
		["camera_lenta", "Câmera lenta na cortada e no toque", "chave", null],
		["balanco_camera", "Balanço da cabeça ao correr", "barra", [0.0, 1.5, 0.05]],
		["sensibilidade", "Sensibilidade do olhar", "barra", [0.3, 2.5, 0.05]],
		["inverter_y", "Inverter olhar vertical", "chave", null],
	],
	[
		["volume_geral", "Volume geral", "barra", [0.0, 1.0, 0.05]],
		["volume_efeitos", "Bola e batidas", "barra", [0.0, 1.0, 0.05]],
		["volume_voz", "Vozes dos jogadores", "barra", [0.0, 1.0, 0.05]],
		["volume_ambiente", "Torcida e ambiente", "barra", [0.0, 1.0, 0.05]],
	],
	[
		["tamanho_botoes", "Tamanho dos botões", "barra", [0.7, 1.4, 0.05]],
		["vibracao", "Vibrar nos impactos fortes", "chave", null],
		["botoes_avancados", "Botões de golpe e altura (avançado)", "chave", null],
	],
]
const LARGURA_CARTAO := 900.0
const ALTURA_LISTA := 380.0
const LARGURA_ROTULO := 430.0

var _aba := 0
var _botoes_aba: Array[Button] = []
var _lista: VBoxContainer
## Para os testes: chave -> controle que a edita.
var controles_por_chave := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # funciona com o jogo pausado
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(TemaUI.veu())
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var cartao := TemaUI.cartao(26)
	cartao.custom_minimum_size.x = LARGURA_CARTAO
	centro.add_child(cartao)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 16)
	cartao.add_child(coluna)
	coluna.add_child(TemaUI.titulo("CONFIGURAÇÕES", 40))

	var abas := HBoxContainer.new()
	abas.alignment = BoxContainer.ALIGNMENT_CENTER
	abas.add_theme_constant_override("separation", 10)
	for i in ABAS.size():
		var b := TemaUI.botao(ABAS[i], 22)
		b.custom_minimum_size.x = 190
		b.pressed.connect(_mostrar_aba.bind(i))
		abas.add_child(b)
		_botoes_aba.append(b)
	coluna.add_child(abas)

	var rolagem := ScrollContainer.new()
	rolagem.custom_minimum_size.y = ALTURA_LISTA
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	coluna.add_child(rolagem)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 12)
	rolagem.add_child(_lista)

	var rodape := HBoxContainer.new()
	rodape.alignment = BoxContainer.ALIGNMENT_CENTER
	rodape.add_theme_constant_override("separation", 16)
	var padrao := TemaUI.botao("  RESTAURAR PADRÃO  ", 22)
	padrao.pressed.connect(_restaurar)
	rodape.add_child(padrao)
	var ok := TemaUI.botao("  PRONTO  ", 26, true)
	ok.custom_minimum_size.x = 240
	ok.pressed.connect(fechar_tela)
	rodape.add_child(ok)
	coluna.add_child(rodape)
	_mostrar_aba(0)


func _mostrar_aba(i: int) -> void:
	_aba = i
	for k in _botoes_aba.size():
		TemaUI.pintar(_botoes_aba[k], k == i)
	for filho in _lista.get_children():
		filho.queue_free()
	controles_por_chave.clear()
	for linha in LINHAS[i]:
		_lista.add_child(_criar_linha(linha))


func _criar_linha(linha: Array) -> Control:
	var chave: String = linha[0]
	var caixa := HBoxContainer.new()
	caixa.add_theme_constant_override("separation", 16)
	var r := TemaUI.rotulo(linha[1], 22, TemaUI.COR_TEXTO, false)
	r.custom_minimum_size.x = LARGURA_ROTULO
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	caixa.add_child(r)
	match linha[2]:
		"chave":
			var b := TemaUI.botao("", 22)
			b.custom_minimum_size.x = 200
			b.pressed.connect(func():
				Sessao.definir(chave, not bool(Sessao._ler(chave)))
				_pintar_chave(b, chave)
				mudou.emit(chave))
			_pintar_chave(b, chave)
			caixa.add_child(b)
			controles_por_chave[chave] = b
		"barra":
			var f: Array = linha[3]
			var s := TemaUI.barra(f[0], f[1], f[2], float(Sessao._ler(chave)))
			s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var valor := TemaUI.rotulo("", 22, TemaUI.COR_OURO)
			valor.custom_minimum_size.x = 80
			valor.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			valor.text = _texto_valor(chave, s.value)
			s.value_changed.connect(func(v: float):
				Sessao.definir(chave, v)
				valor.text = _texto_valor(chave, v)
				mudou.emit(chave))
			caixa.add_child(s)
			caixa.add_child(valor)
			controles_por_chave[chave] = s
		"opcoes":
			var nomes: Array = linha[3]
			var grupo := HBoxContainer.new()
			grupo.add_theme_constant_override("separation", 8)
			var botoes: Array[Button] = []
			for k in nomes.size():
				var b := TemaUI.botao(nomes[k], 20)
				b.custom_minimum_size.x = 140
				botoes.append(b)
				grupo.add_child(b)
			for k in botoes.size():
				botoes[k].pressed.connect(func():
					Sessao.definir(chave, k)
					_pintar_opcoes(botoes, k)
					mudou.emit(chave))
			_pintar_opcoes(botoes, int(Sessao._ler(chave)))
			caixa.add_child(grupo)
			controles_por_chave[chave] = grupo
	return caixa


func _pintar_chave(b: Button, chave: String) -> void:
	var ligado := bool(Sessao._ler(chave))
	b.text = "LIGADO" if ligado else "DESLIGADO"
	TemaUI.pintar(b, ligado)


func _pintar_opcoes(botoes: Array[Button], escolhido: int) -> void:
	for k in botoes.size():
		TemaUI.pintar(botoes[k], k == escolhido)


## Volumes e escalas aparecem em porcentagem.
func _texto_valor(_chave: String, v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


func _restaurar() -> void:
	Sessao.restaurar_padrao()
	for k in Sessao.CHAVES:
		mudou.emit(k)
	_mostrar_aba(_aba)


func fechar_tela() -> void:
	Sessao.salvar_preferencias()
	fechar.emit()

