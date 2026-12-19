## Cena do jogo: monta renderização pixelada, cenário, o atleta do jogador em
## 1ª pessoa, a bola e o Modo 4x4; liga os controles touch e o placar.
extends Node

const COR_OURO := Color("d9b45a")
const COR_FUNDO := Color("141b2e")

@export var quadra: ConfigQuadra = preload("res://data/quadra_oficial.tres")
@export var config_bola: ConfigBola = preload("res://data/bola_oficial.tres")
@export var atleta_cfg: ConfigAtleta = preload("res://data/atleta_jogador.tres")
@export var controles_cfg: ConfigControles = preload("res://data/controles_padrao.tres")
@export var grafico: ConfigGrafico = preload("res://data/grafico_padrao.tres")

var pipeline: PipelinePixel
var jogador: AtletaJogador
var bola: Bola
var modo: Modo4x4
var controles: ControlesTouch
var maos: MaosPrimeiraPessoa
var _rotulo_msg: Label
var _rotulo_fps: Label
var som: SomJogo
var feedback: FeedbackJogo
var _salto_de_ataque := false
## Bloqueio assistido: apertou na rede no chão → o pulo sai sozinho na hora do ataque.
var _bloqueio_programado := false
var _t_bloqueio_prog := 0.0
## Levantar pulando: segurar o botão de ação na hora de levantar carrega o pulo; soltar salta
## e o toque continua armado no ar.
var _salto_para_levantar := false
var _t_segurando_levante := 0.0
## Botões que estão segurados agora (pelos sinais de apertar/soltar).
var _segurados := {}
var _carregando_saque := false
## Ação lógica que o botão de ação disparou ao ser apertado (a mesma é solta depois).
var _id_acao_ativa: StringName = &""
var _guia: GuiaBola
var _forca_saque := 0.0
var _barra: BarraForca
var _arco_cache := [-1, Vector3.INF, -1.0]  # tipo, alvo, força do último arco calculado
var _dt_real := 0.0
## Marcadores no chão: para onde a bola vai (principal) e as opções de levantamento.
var _marcador: MarcadorAlvo
var _marcadores_lev: Array[MarcadorAlvo] = []
## Botões na tela (a partir do canto inferior direito): UM botão de ação que muda sozinho
## conforme a jogada, o mergulho e até dois botões pequenos (tipo de saque / altura do
## levantamento e "2ª bola"). Os ids antigos (manchete, toque, ataque...) continuam existindo
## só como ações lógicas: o botão de ação os aciona (e o teclado também).
const POS_ACAO := Vector2(150, 160)
const RAIO_ACAO := 104.0
const POS_MERGULHO := Vector2(340, 255)
const RAIO_MERGULHO := 50.0
## Botão FIXO de recepção (manchete): sempre à vista, para qualquer jogador.
const POS_RECEBER := Vector2(340, 140)
const RAIO_RECEBER := 64.0
const POS_CHIP_A := Vector2(245, 380)
const POS_CHIP_B := Vector2(140, 360)
const POS_CHIP_C := Vector2(350, 375)
const RAIO_CHIP := 46.0
## Botão "BOLA!" (pedir o levantamento): aparece para os atacantes quando o time vai levantar.
const POS_PEDIR := Vector2(480, 200)
const RAIO_PEDIR := 52.0
## Só vale tocar/receber sozinho (botão de ação) se a bola vai cair a até esta distância (m).
const DIST_ACAO_BOLA := 5.0
## Mais longe da rede que isto (m), o 3º toque é manchete (não dá para atacar do fundo).
const DIST_ATAQUE_MAX_Z := 5.0
const NOME_SAQUE := {TipoSaque.Tipo.POR_BAIXO: "BAIXO", TipoSaque.Tipo.FLUTUANTE: "FLUTUANTE",
	TipoSaque.Tipo.VIAGEM: "VIAGEM", TipoSaque.Tipo.POR_CIMA: "CIMA"}
const TIPO_POR_BOTAO := {&"saque_baixo": TipoSaque.Tipo.POR_BAIXO,
	&"saque_flutuante": TipoSaque.Tipo.FLUTUANTE, &"saque_viagem": TipoSaque.Tipo.VIAGEM,
	&"saque_cima": TipoSaque.Tipo.POR_CIMA}
## Recalcular o arco do saque só quando a mira (m) ou a força mudarem mais que isto.
const ARCO_PASSO_ALVO := 0.2
const ARCO_PASSO_FORCA := 0.03
## Posição da barra de força (canto superior esquerdo; o jogador fica parado no saque).
const POS_BARRA := Vector2(40, 140)
const NOMES_ALTURA := ["RÁPIDA", "MÉDIA", "ALTA"]
## FRENTE/COSTAS são relativos ao corpo: a ponta para onde você está virado, ou a de trás.
const ESCOLHA_POR_BOTAO := {&"lev_frente": Modo4x4.LEV_PARA_FRENTE, &"lev_costas": Modo4x4.LEV_DE_COSTAS,
	&"lev_passar": Modo4x4.LEV_PASSAR}
## Perto da rede (m) e devagar (fração da velocidade máxima) = o botão de ataque vira BLOQUEIO.
const DIST_REDE_BLOQUEIO := 1.3
## Segurando o botão de levantar por este tempo (s), o jogador carrega o pulo (levantamento no ar).
const TEMPO_PULO_LEVANTE := 0.22
const FRACAO_VEL_BLOQUEIO := 0.35
## Com a bola do adversário, o pulo é bloqueio até DIST_REDE_BLOQUEIO × isto (m) da rede.
const FATOR_ZONA_BLOQUEIO := 1.5
## Bola já este tanto (m) dentro do nosso lado: aí o pulo na rede é ataque (bola de graça).
const DIST_BOLA_NOSSO_LADO_M := 0.3
## ...e vindo para o nosso fundo a mais que isto (m/s).
const VEL_BOLA_VINDO_MS := 0.5
## Leitura da direção do ataque (frações da meia largura): atacante na ponta, quanto a bola cruza
## para ser diagonal e quão perto da lateral é paralela.
const LIMITE_PONTA_ATAQUE := 0.35
const LIMITE_DIAGONAL_ATAQUE := 0.6
const LIMITE_PARALELA_ATAQUE := 0.55
## Distância da rede (m) do marcador de bloqueio.
const DIST_MARCADOR_BLOQUEIO := 0.5
const COR_OPCAO := Color(0.78, 0.82, 0.95, 0.55)
var _tempo_msg := 0.0
## Tempo real (s) que ainda falta da pausa de impacto (cortada forte / bloqueio de ponto).
var _pausa_impacto := 0.0
var _camada: CanvasLayer
## Pausa e configurações (abrem por cima do jogo congelado).
var _tela_pausa: TelaPausa
var _tela_config: TelaConfiguracoes
var _tela_como_jogar: TelaComoJogar
var _botao_pausa: Button
var _partida_acabou := false
## Valores de fábrica que as preferências multiplicam.
var _sensibilidade_base := 0.0
var _tamanho_botoes_base := 1.0
## Posição e tamanho do botão de pausa (canto superior direito, px).
const MARGEM_PAUSA := Vector2(16, 12)
const TAMANHO_PAUSA := Vector2(76, 64)
## Vibração nas batidas fortes (ms) e até que distância do jogador (m) ela vale.
const VIBRACAO_MS := 45
const DIST_VIBRACAO_M := 6.0


func _ready() -> void:
	# As preferências salvas valem também quando a cena abre direto (testes, captura).
	Sessao.carregar_preferencias()
	grafico = grafico.duplicate()
	grafico.fator_resolucao = Sessao.fator_resolucao()
	controles_cfg = controles_cfg.duplicate()
	_sensibilidade_base = controles_cfg.sensibilidade
	_tamanho_botoes_base = controles_cfg.tamanho_botoes
	pipeline = PipelinePixel.new(grafico)
	add_child(pipeline)
	var mundo := pipeline.raiz_mundo()
	var cenario := ConstrutorCenario.new()
	cenario.quadra = quadra
	mundo.add_child(cenario)

	jogador = AtletaJogador.new()
	jogador.config = atleta_cfg
	jogador.controles = controles_cfg
	mundo.add_child(jogador)
	pipeline.seguir(jogador.olhos, controles_cfg.fov)
	maos = MaosPrimeiraPessoa.new()
	jogador.olhos.add_child(maos)
	maos.configurar(_aparencia_jogador(), atleta_cfg.altura)

	bola = Bola.new()
	bola.config_bola = config_bola
	bola.config_quadra = quadra
	bola.escala_visual = controles_cfg.escala_visual_bola
	bola.escala_por_metro = controles_cfg.escala_bola_por_metro
	bola.escala_max = controles_cfg.escala_bola_max
	mundo.add_child(bola)

	# Sons: dentro do mundo 3D (mesmo viewport do ouvinte), ouvindo pelos olhos do jogador.
	som = SomJogo.new()
	mundo.add_child(som)
	som.definir_ouvinte(jogador.olhos)
	som.iniciar_ambiente()

	modo = Modo4x4.new()
	modo.som = som
	add_child(modo)
	modo.configurar(mundo, quadra, config_bola, jogador, bola)
	modo.conectar_sinais_bots()
	jogador.saltou.connect(_ao_saltar)
	jogador.aterrissou.connect(_ao_aterrissar)
	modo.mensagem.connect(_mostrar)
	modo.partida_acabou.connect(_mostrar_resumo)
	modo.jogada_especial.connect(_ao_jogada_especial)
	_criar_marcadores(mundo)
	_criar_interface()
	feedback = FeedbackJogo.new()
	add_child(feedback)
	feedback.configurar(modo, jogador, bola, quadra, pipeline, mundo, _camada)
	_aplicar_preferencias()
	get_tree().paused = false
	_mostrar("Você é o %s — bom jogo!" % modo.nome_papel_jogador().to_lower(), 3.0)
	modo.iniciar()


## Aplica as configurações do jogador (no início e na hora, quando mudam na tela de configurações).
func _aplicar_preferencias(_chave := "") -> void:
	controles_cfg.sensibilidade = _sensibilidade_base * Sessao.sensibilidade
	controles_cfg.inverter_y = Sessao.inverter_y
	controles_cfg.tamanho_botoes = _tamanho_botoes_base * Sessao.tamanho_botoes
	controles.queue_redraw()
	AtletaJogador.fator_balanco = Sessao.balanco_camera
	if grafico.fator_resolucao != Sessao.fator_resolucao():
		grafico.fator_resolucao = Sessao.fator_resolucao()
		pipeline.aplicar_grafico()
	_rotulo_fps.visible = Sessao.mostrar_fps or grafico.mostrar_fps
	feedback.efeitos.visuais = Sessao.efeitos_visuais
	# Sem os botões avançados, golpe e altura do levantamento saem da mira.
	modo.golpe_automatico = not Sessao.botoes_avancados
	modo.altura_automatica = not Sessao.botoes_avancados
	if som != null:
		som.definir_volume_geral(Sessao.volume_geral)
		som.definir_volume_efeitos(Sessao.volume_efeitos)
		som.definir_volume_voz(Sessao.volume_voz)
		som.definir_volume_ambiente(Sessao.volume_ambiente)


# ---------------- Pausa ----------------

func pausado() -> bool:
	return _tela_pausa != null


func pausar() -> void:
	if pausado() or _partida_acabou:
		return
	controles.soltar_tudo()
	Engine.time_scale = 1.0
	_pausa_impacto = 0.0
	get_tree().paused = true
	_tela_pausa = TelaPausa.new()
	var p := modo.placar
	_tela_pausa.subtitulo = "Set %d · %d x %d" % [p.set_atual,
		p.pontos_de(jogador.lado), p.pontos_de(-jogador.lado)]
	_tela_pausa.continuar.connect(continuar)
	_tela_pausa.configuracoes.connect(_abrir_configuracoes)
	_tela_pausa.como_jogar.connect(_abrir_como_jogar)
	_tela_pausa.reiniciar.connect(func():
		get_tree().paused = false
		get_tree().reload_current_scene())
	_tela_pausa.menu.connect(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/main.tscn"))
	_camada.add_child(_tela_pausa)
	_botao_pausa.visible = false


func continuar() -> void:
	if not pausado():
		return
	_fechar_sobrepostas()
	_tela_pausa.queue_free()
	_tela_pausa = null
	_botao_pausa.visible = true
	get_tree().paused = false
	_ultimo_tick_us = 0


func _abrir_configuracoes() -> void:
	_tela_config = TelaConfiguracoes.new()
	_tela_config.mudou.connect(_aplicar_preferencias)
	_tela_config.fechar.connect(_fechar_sobrepostas)
	_camada.add_child(_tela_config)


func _abrir_como_jogar() -> void:
	_tela_como_jogar = TelaComoJogar.new()
	_tela_como_jogar.process_mode = Node.PROCESS_MODE_ALWAYS
	_tela_como_jogar.fechar.connect(_fechar_sobrepostas)
	_camada.add_child(_tela_como_jogar)


## Fecha configurações/como jogar (volta para a tela de pausa). Diz se havia alguma aberta.
func _fechar_sobrepostas() -> bool:
	var havia := false
	if is_instance_valid(_tela_config):
		Sessao.salvar_preferencias()
		_tela_config.queue_free()
		havia = true
	if is_instance_valid(_tela_como_jogar):
		_tela_como_jogar.queue_free()
		havia = true
	_tela_config = null
	_tela_como_jogar = null
	return havia


## Voltar (botão do Android ou Esc): fecha a tela de cima, retoma, ou pausa.
func voltar() -> void:
	if _fechar_sobrepostas():
		return
	if pausado():
		continuar()
	else:
		pausar()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel") or (evento is InputEventKey and evento.pressed \
			and not evento.echo and evento.keycode == KEY_P):
		get_viewport().set_input_as_handled()
		voltar()


func _notification(o: int) -> void:
	match o:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			voltar()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			# Saiu do app (ligação, outra tela): pausa sozinho.
			if is_inside_tree() and not Sessao.autojogo and modo != null:
				pausar()


func _aparencia_jogador() -> AparenciaAtleta:
	var ap := AparenciaAtleta.new()
	ap.cor_camiseta = Color("2c3a5e")
	ap.cor_pele = Color("c99a7c")
	return ap


func _criar_interface() -> void:
	_camada = CanvasLayer.new()
	add_child(_camada)
	controles = ControlesTouch.new(controles_cfg)
	_camada.add_child(controles)
	controles.adicionar_botao(&"acao", "PULAR", POS_ACAO, RAIO_ACAO)
	controles.adicionar_botao(&"manchete", "RECEBER", POS_RECEBER, RAIO_RECEBER)
	controles.adicionar_botao(&"peixinho", "MERGULHO", POS_MERGULHO, RAIO_MERGULHO)
	controles.adicionar_botao(&"chip_a", "", POS_CHIP_A, RAIO_CHIP)
	controles.adicionar_botao(&"chip_b", "2ª BOLA", POS_CHIP_B, RAIO_CHIP)
	controles.adicionar_botao(&"chip_c", "FINTA", POS_CHIP_C, RAIO_CHIP)
	controles.definir_visivel(&"chip_a", false)
	controles.definir_visivel(&"chip_b", false)
	controles.definir_visivel(&"chip_c", false)
	controles.adicionar_botao(&"pedir", "BOLA!", POS_PEDIR, RAIO_PEDIR)
	controles.definir_visivel(&"pedir", false)
	controles.botao_apertado.connect(_ao_botao)
	controles.botao_solto.connect(_ao_botao_solto)
	_guia = GuiaBola.new()
	_camada.add_child(_guia)


	_rotulo_msg = _rotulo(26, COR_OURO)
	_rotulo_msg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_rotulo_msg.position.y = 70
	_camada.add_child(_rotulo_msg)
	_barra = BarraForca.new()
	_barra.visible = false
	_camada.add_child(_barra)
	_rotulo_fps = _rotulo(16, Color(0.8, 0.85, 1.0))
	_rotulo_fps.position = Vector2(12, 10)
	_rotulo_fps.visible = grafico.mostrar_fps
	_camada.add_child(_rotulo_fps)
	_botao_pausa = TemaUI.botao("II", 30)
	_botao_pausa.focus_mode = Control.FOCUS_NONE
	_botao_pausa.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_botao_pausa.size = TAMANHO_PAUSA
	_botao_pausa.position = Vector2(-TAMANHO_PAUSA.x - MARGEM_PAUSA.x, MARGEM_PAUSA.y)
	_botao_pausa.pressed.connect(pausar)
	_camada.add_child(_botao_pausa)


func _rotulo(tam: int, cor: Color) -> Label:
	var r := Label.new()
	r.add_theme_font_size_override("font_size", tam)
	r.add_theme_color_override("font_color", cor)
	r.add_theme_color_override("font_outline_color", Color("0d1222"))
	r.add_theme_constant_override("outline_size", 6)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.grow_horizontal = Control.GROW_DIRECTION_BOTH
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Botões da tela -> ações lógicas.
func _ao_botao(id: StringName) -> void:
	match id:
		&"acao":
			if _id_acao_ativa != &"":
				return  # já tem um dedo no botão de ação
			_id_acao_ativa = _id_acao()
			_ao_apertar(_id_acao_ativa)
		&"chip_a", &"chip_b", &"chip_c":
			_ao_chip(id)
		_:
			_ao_apertar(id)


func _ao_botao_solto(id: StringName) -> void:
	if id == &"acao":
		if _id_acao_ativa != &"":
			_ao_soltar(_id_acao_ativa)
		_id_acao_ativa = &""
	elif id != &"chip_a" and id != &"chip_b" and id != &"chip_c":
		_ao_soltar(id)


## O que os 3 botões pequenos fazem agora: no saque, o tipo; para o levantador (sempre) ou na hora
## de levantar, altura e 2ª bola; para os atacantes, força, efeito e finta da cortada.
func _modo_chips() -> StringName:
	if _jogador_sacando():
		return &"saque"
	if modo.contexto.papel(jogador) == ContextoJogo.Papel.LEVANTADOR or _hora_de_levantar():
		return &"levantar"
	return &"atacar"


func _ao_chip(id: StringName) -> void:
	match [_modo_chips(), id]:
		[&"saque", &"chip_a"]:
			var t := ((modo.tipo_saque_jogador + 1) % NOME_SAQUE.size()) as TipoSaque.Tipo
			modo.tipo_saque_jogador = t
			_mostrar(Contato.descricao(t), 2.0)
		[&"levantar", &"chip_a"]:
			_ao_apertar(&"lev_altura")
		[&"levantar", &"chip_b"]:
			_ao_apertar(&"lev_passar")
		[&"atacar", &"chip_a"]:
			modo.forca_ataque_jogador = (modo.forca_ataque_jogador + 1) % OpcoesAtaque.FORCAS.size()
		[&"atacar", &"chip_b"]:
			modo.golpe_jogador = ((int(modo.golpe_jogador) + 1) % OpcoesAtaque.NOMES_GOLPE.size()) as OpcoesAtaque.Golpe
		[&"atacar", &"chip_c"]:
			modo.finta_jogador = not modo.finta_jogador


## O que o botão de ação faz agora (id lógico). Ele muda com a jogada: sacar, receber (manchete),
## levantar (toque) ou pular/atacar/bloquear. No ar, bate (ou bloqueia).
func _id_acao() -> StringName:
	if _jogador_sacando():
		return &"ataque"
	if not jogador.no_chao():
		return &"toque" if _hora_de_levantar() else &"ataque"
	var c := modo.contexto
	# Na rede com a bola levantada do outro lado: o botão é do bloqueio.
	if _vai_bloquear() and c.toques_de(-jogador.lado) >= 2:
		return &"ataque"
	if c.fase == ContextoJogo.Fase.BOLA_EM_JOGO and c.ultimo_toque != jogador \
			and ContextoJogo.lado_do_ponto(c.previsao_ponto) == jogador.lado:
		var p := jogador.posicao_fisica()
		if Vector2(c.previsao_ponto.x - p.x, c.previsao_ponto.z - p.z).length() <= DIST_ACAO_BOLA:
			if c.toques_de(jogador.lado) == 1 and (c.papel(jogador) == ContextoJogo.Papel.LEVANTADOR \
					or _setter_recebeu(c)):
				return &"toque"
			if c.toques_de(jogador.lado) <= 1:
				return &"manchete"
			# 3º toque: ataca perto da rede; lá no fundo só dá para devolver de manchete.
			if absf(p.z) > DIST_ATAQUE_MAX_Z:
				return &"manchete"
	return &"ataque"


## O levantador do meu time acabou de receber a 1ª bola: o líbero ou um atacante levanta a 2ª.
func _setter_recebeu(c: ContextoJogo) -> bool:
	return c.toques_lado == 1 and c.ultimo_toque != null and c.ultimo_toque.lado == jogador.lado \
		and c.papel(c.ultimo_toque) == ContextoJogo.Papel.LEVANTADOR \
		and c.papel(jogador) != ContextoJogo.Papel.LEVANTADOR


func _rotulo_acao() -> String:
	if _jogador_sacando():
		return "SACAR"
	if not jogador.no_chao():
		if _hora_de_levantar():
			return "LEVANTAR"
		return "BLOQUEAR" if _vai_bloquear() else "BATER"
	match _id_acao():
		&"toque": return "LEVANTAR"
		&"manchete": return "RECEBER"
	if _vai_bloquear():
		return "BLOQUEAR"
	var c := modo.contexto
	return "ATACAR" if c.lado_posse == jogador.lado and c.toques_de(jogador.lado) >= 2 else "PULAR"


func _ao_apertar(id: StringName) -> void:
	_segurados[id] = true
	match id:
		&"saltar": jogador.segurando_salto = true
		&"manchete": modo.armar_jogador(Atleta.Acao.MANCHETE)
		&"toque": modo.armar_jogador(Atleta.Acao.TOQUE)
		&"saque_baixo", &"saque_flutuante", &"saque_cima", &"saque_viagem":
			modo.tipo_saque_jogador = TIPO_POR_BOTAO[id]
			_mostrar(Contato.descricao(modo.tipo_saque_jogador), 2.0)
		&"lev_frente", &"lev_costas", &"lev_passar":
			_escolher_levantamento(ESCOLHA_POR_BOTAO[id])
		&"lev_altura":
			modo.altura_levantamento = (modo.altura_levantamento + 1) % NOMES_ALTURA.size()
		&"ataque":
			if _jogador_sacando():
				if not modo.saque_lancado():
					_carregando_saque = true
					_forca_saque = 0.0
			elif jogador.no_chao() and _vai_bloquear():
				_programar_bloqueio()
			elif jogador.no_chao():
				# Segurar ATAQUE no chão carrega o pulo; soltar salta (e a batida fica armada).
				_salto_de_ataque = true
				jogador.segurando_salto = true
			elif modo.acao_armada_jogador == Atleta.Acao.ATAQUE:
				modo.bater_agora_jogador()  # 2º toque no ar: bate na hora (manual)
			else:
				_armar_no_ar()
		&"peixinho": jogador.iniciar_acao(Atleta.Acao.PEIXINHO)
		&"chamar":
			modo.contexto.chamada = jogador
			_mostrar("MINHA!", 0.8)
		&"pedir":
			if modo.pedir_bola_jogador():
				_mostrar("BOLA! O levantador vai procurar você", 1.2)


func _ao_soltar(id: StringName) -> void:
	_segurados.erase(id)
	if id == &"ataque" and _carregando_saque:
		_carregando_saque = false
		modo.jogador_soltar_saque(jogador.ponto_mirado(quadra), _forca_saque)
		return
	# Soltar ATAQUE sempre solta o salto (a menos que o dedo ainda esteja no SALTAR):
	# assim nada fica "segurando" sem dedo (ex.: depois de um peixinho no meio da carga).
	if id == &"toque" and _salto_para_levantar:
		jogador.segurando_salto = false  # soltou: salta e o toque rearma no ar (_ao_saltar)
	if id == &"saltar" or (id == &"ataque" and not _segurados.has(&"saltar")):
		jogador.segurando_salto = false


func _ao_saltar(_impulso: float) -> void:
	if _salto_de_ataque:
		_armar_no_ar()
	elif _salto_para_levantar:
		modo.acao_armada_jogador = Atleta.Acao.NENHUMA
		modo.armar_jogador(Atleta.Acao.TOQUE)


## Pausa de impacto nas batidas mais fortes (não vale no autojogo, que acelera o tempo).
func _ao_jogada_especial(tipo: StringName, _a: Atleta, _p: Vector3) -> void:
	if Sessao.autojogo:
		return
	if not (tipo == &"cortada_forte" or tipo == &"bloqueio_ponto" or tipo == &"bloqueio_quebrado"):
		return
	if Sessao.vibracao and _a != null and _a.posicao_fisica().distance_to(jogador.posicao_fisica()) < DIST_VIBRACAO_M:
		Input.vibrate_handheld(VIBRACAO_MS)
	if Sessao.tremor_camera and controles_cfg.pausa_impacto_s > 0.0 and tipo != &"bloqueio_quebrado":
		_pausa_impacto = controles_cfg.pausa_impacto_s


func _ao_aterrissar() -> void:
	_salto_de_ataque = false
	_salto_para_levantar = false
	if jogador.acao == Atleta.Acao.BLOQUEIO:
		jogador.encerrar_acao()  # o bloqueio acaba quando os pés voltam ao chão


## Adversário com a bola no 2º/3º toque e o jogador perto da rede: hora de bloquear.
func _hora_de_bloquear() -> bool:
	var c := modo.contexto
	return c.fase == ContextoJogo.Fase.BOLA_EM_JOGO and c.lado_posse == -jogador.lado \
		and c.toques_lado >= 2 and absf(jogador.posicao_fisica().z) < DIST_REDE_BLOQUEIO * FATOR_ZONA_BLOQUEIO


## Bloqueio assistido: um toque no botão perto da rede deixa o bloqueio "armado". O pulo sai
## sozinho (salto máximo) quando o atacante adversário sobe ou a bola chega na rede, e o corpo
## desliza para a frente do atacante. Assim dá para bloquear sem acertar o tempo no dedo.
func _programar_bloqueio() -> void:
	_bloqueio_programado = true
	_t_bloqueio_prog = 0.0
	_mostrar("BLOQUEIO ARMADO", 0.8)


func _atualizar_bloqueio_programado() -> void:
	if jogador.controlado_por_bot:
		_bloqueio_programado = false
		return
	var no_ar_bloqueando := jogador.estado == Atleta.Estado.AR and jogador.acao == Atleta.Acao.BLOQUEIO
	if _bloqueio_programado or no_ar_bloqueando:
		_deslizar_para_bloqueio()
	if not _bloqueio_programado:
		return
	_t_bloqueio_prog += _dt_real
	if _t_bloqueio_prog > controles_cfg.espera_max_bloqueio_s or not _vai_bloquear():
		_bloqueio_programado = false
		return
	if not jogador.no_chao():
		_bloqueio_programado = false
		return
	if _momento_de_saltar_bloqueio() and jogador.saltar_agora(1.0):
		_bloqueio_programado = false
		jogador.iniciar_acao(Atleta.Acao.BLOQUEIO)


## Hora do pulo: um adversário perto da rede já subiu (e está quase no topo do salto) ou a bola
## que vem para o nosso lado chega na rede em instantes.
func _momento_de_saltar_bloqueio() -> bool:
	# Antes do levantamento quem pula na rede é o levantador: só o 3º toque é ataque.
	var ja_levantou := modo.contexto.toques_de(-jogador.lado) >= 2
	for a in modo.contexto.atletas_do_lado(-jogador.lado):
		if ja_levantou and a.estado == Atleta.Estado.AR and absf(a.posicao_fisica().z) < DIST_REDE_BLOQUEIO \
				and a.velocidade.y < controles_cfg.vel_subida_atacante_bloqueio:
			return true
	var f := bola.fisica
	var vz := f.velocidade.z * jogador.lado
	if vz > 0.0:
		var t_rede := -f.posicao.z * jogador.lado / vz
		if t_rede >= 0.0 and t_rede < controles_cfg.tempo_bola_rede_bloqueio_s:
			return true
	return false


## Empurra o jogador de lado até a frente do provável atacante (sem tirar o controle).
func _deslizar_para_bloqueio() -> void:
	var alvo := _ponto_bloqueio()
	var dx := alvo.x - jogador.posicao_fisica().x
	if absf(dx) < 0.05:
		return
	var passo := signf(dx) * minf(absf(dx), controles_cfg.ima_bloqueio_velocidade * _dt_real)
	jogador.empurrar(Vector3(passo, 0.0, 0.0))


## Onde bloquear: na rede, na frente do adversário mais perto da bola (o provável atacante).
func _ponto_bloqueio() -> Vector3:
	var bola_pos := bola.fisica.posicao
	var melhor := bola_pos
	var melhor_d := INF
	for a in modo.contexto.atletas_do_lado(-jogador.lado):
		var d := a.posicao_fisica().distance_to(bola_pos)
		if d < melhor_d:
			melhor_d = d
			melhor = a.posicao_fisica()
	return Vector3(melhor.x, 0.0, DIST_MARCADOR_BLOQUEIO * jogador.lado)


## Barra de força e botões de tipo durante o saque do jogador.
func _atualizar_saque() -> void:
	var antes := _jogador_sacando() and not modo.saque_lancado()
	if not antes:
		_carregando_saque = false
	_barra.visible = antes
	if not antes:
		return
	if _carregando_saque:
		_forca_saque = minf(_forca_saque + _dt_real / controles_cfg.tempo_barra_saque, 1.0)
	var t := modo.tipo_saque_jogador
	_barra.zona = Contato.zona_ideal(t)
	_barra.forca = _forca_saque if _carregando_saque else 0.0
	var forca_mostrada := _forca_saque if _carregando_saque else (_barra.zona.x + _barra.zona.y) * 0.5
	_barra.texto = "%d km/h" % roundi(Contato.velocidade_kmh(t, forca_mostrada))
	_barra.position = POS_BARRA


## Arco da trajetória prevista do saque (recalcula só quando tipo, mira ou força mudam).
func _atualizar_arco_saque(alvo: Vector3) -> void:
	var t := modo.tipo_saque_jogador
	var z := Contato.zona_ideal(t)
	var forca := _forca_saque if _carregando_saque else (z.x + z.y) * 0.5
	if _arco_cache[0] == t and (_arco_cache[1] as Vector3).distance_to(alvo) < ARCO_PASSO_ALVO \
			and absf(_arco_cache[2] - forca) < ARCO_PASSO_FORCA:
		return
	_arco_cache = [t, alvo, forca]
	var origem := Contato.ponto_contato_saque(t, jogador)
	_marcador.definir_arco(Contato.prever_trajetoria(config_bola, quadra, origem, alvo, t, forca))


## Toca de novo no mesmo botão = volta a escolher pelo olhar.
func _escolher_levantamento(indice: int) -> void:
	modo.escolha_levantamento = -1 if modo.escolha_levantamento == indice else indice


## Hora de levantar: o jogador é o levantador e a bola do 1º toque vem para o lado dele,
## ou o jogo sugere o toque.
func _hora_de_levantar() -> bool:
	var c := modo.contexto
	if c.fase != ContextoJogo.Fase.BOLA_EM_JOGO or c.lado_posse != jogador.lado:
		return false
	if c.ultimo_toque == jogador:
		return false  # não levanta a própria recepção (seriam dois toques)
	# Levantador, ou líbero/atacante quando o levantador recebeu a primeira bola.
	var setter_recebeu := _setter_recebeu(c)
	return (c.toques_de(jogador.lado) == 1 and c.papel(jogador) == ContextoJogo.Papel.LEVANTADOR) \
		or setter_recebeu \
		or _acao_sugerida() == &"toque"


## Botão "BOLA!": só para atacante, enquanto o time ainda não levantou; marcado depois de pedir.
func _atualizar_botao_pedir() -> void:
	var pode := not Sessao.autojogo and modo.pode_pedir_bola()
	controles.definir_visivel(&"pedir", pode)
	if pode:
		controles.renomear_botao(&"pedir", "✓ BOLA!" if modo.contexto.pedido_bola == jogador else "BOLA!")


## Mostra e nomeia os 3 botões pequenos conforme o modo (ver _modo_chips). Ficam SEMPRE à vista
## para o papel (o levantador prepara a jogada antes da bola chegar).
func _atualizar_botoes_levantamento() -> void:
	var modo_chips := _modo_chips()
	var marcado_passar := modo.escolha_levantamento == Modo4x4.LEV_PASSAR
	if modo_chips != &"saque" and not Sessao.botoes_avancados:
		_chips(false, false, false)  # golpe e altura automáticos: só o saque tem botão de tipo
		return
	match modo_chips:
		&"saque":
			_chips(true, false, false)
			controles.renomear_botao(&"chip_a", NOME_SAQUE[modo.tipo_saque_jogador])
		&"levantar":
			_chips(true, true, false)
			controles.renomear_botao(&"chip_a", NOMES_ALTURA[modo.altura_levantamento])
			controles.renomear_botao(&"chip_b", "✓ 2ª BOLA" if marcado_passar else "2ª BOLA")
		_:
			_chips(true, true, true)
			controles.renomear_botao(&"chip_a", OpcoesAtaque.NOMES_FORCA[modo.forca_ataque_jogador])
			controles.renomear_botao(&"chip_b", OpcoesAtaque.NOMES_GOLPE[int(modo.golpe_jogador)])
			controles.renomear_botao(&"chip_c", "✓ FINTA" if modo.finta_jogador else "FINTA")


func _chips(a: bool, b: bool, c: bool) -> void:
	controles.definir_visivel(&"chip_a", a)
	controles.definir_visivel(&"chip_b", b)
	controles.definir_visivel(&"chip_c", c)


## No ar: bloqueio se o adversário está com a bola e o jogador está na rede sem passada
## (mãos sobem já); senão a cortada fica armada. Só vale no salto (não no peixinho).
func _armar_no_ar() -> void:
	if jogador.estado != Atleta.Estado.AR or jogador.acao == Atleta.Acao.BLOQUEIO:
		return
	if _vai_bloquear():
		jogador.iniciar_acao(Atleta.Acao.BLOQUEIO)
	else:
		modo.armar_jogador(Atleta.Acao.ATAQUE)


## O botão de ataque vira BLOQUEIO: bola do adversário e o jogador junto da rede, mesmo andando
## de lado para acompanhar o atacante (antes, qualquer deslocamento virava "passada" e o pulo
## armava uma cortada, que mandava a bola para cima). Só é ataque se a bola já passou para o
## nosso lado (bola de graça na rede) ou se não é do adversário.
func _vai_bloquear() -> bool:
	var c := modo.contexto
	if c.fase != ContextoJogo.Fase.BOLA_EM_JOGO or c.lado_posse != -jogador.lado:
		return false
	if absf(jogador.posicao_fisica().z) >= DIST_REDE_BLOQUEIO * FATOR_ZONA_BLOQUEIO:
		return false
	# Bola de graça: já passou para o nosso lado e continua vindo para cá → é ataque.
	var f := bola.fisica
	var de_graca := f.posicao.z * jogador.lado > DIST_BOLA_NOSSO_LADO_M \
		and f.velocidade.z * jogador.lado > VEL_BOLA_VINDO_MS
	return not de_graca


func _jogador_sacando() -> bool:
	return modo.contexto.fase == ContextoJogo.Fase.SAQUE and modo.contexto.sacador == jogador


## Perto da rede sem correr = bloqueio (no chão: devagar; no ar: saltou sem passada).
func _perto_rede_parado() -> bool:
	if absf(jogador.posicao_fisica().z) >= DIST_REDE_BLOQUEIO:
		return false
	if not jogador.no_chao():
		return not jogador.salto_com_passada
	var v := Vector2(jogador.velocidade.x, jogador.velocidade.z).length()
	return v < jogador.config.vel_max_frente * FRACAO_VEL_BLOQUEIO


## Segurando o botão de LEVANTAR: depois de um instante começa a carregar o pulo.
func _atualizar_pulo_de_levantar() -> void:
	if _id_acao_ativa != &"toque":
		_t_segurando_levante = 0.0
		if jogador.no_chao() and not _salto_para_levantar:
			return
		if jogador.estado == Atleta.Estado.CHAO:
			_salto_para_levantar = false
		return
	if not jogador.no_chao() or _salto_para_levantar:
		return
	_t_segurando_levante += _dt_real
	if _t_segurando_levante >= TEMPO_PULO_LEVANTE:
		_salto_para_levantar = true
		jogador.segurando_salto = true


func _mostrar(texto: String, duracao := 2.5) -> void:
	_rotulo_msg.text = texto
	_tempo_msg = duracao


func _process(delta: float) -> void:
	_dt_real = _delta_real()
	if jogador.estado == Atleta.Estado.CHAO and not _segurados.has(&"ataque"):
		_salto_de_ataque = false  # ex.: reposicionado entre rallies sem aterrissar
	_atualizar_saque()
	_atualizar_pulo_de_levantar()
	_atualizar_bloqueio_programado()
	# Rede de segurança: pulo "segurado" sem nenhum dedo nos botões de pulo/ataque solta sozinho
	# (o saque em viagem salta sozinho e fica de fora).
	# (Com o bot no controle do atleta do jogador, quem segura o pulo é o cérebro dele.)
	if not jogador.controlado_por_bot and jogador.segurando_salto and not _segurados.has(&"ataque") and not _segurados.has(&"saltar") \
			and not modo._saque_humano_ativo and _id_acao_ativa == &"":
		jogador.segurando_salto = false
	jogador.entrada_mover = controles.vetor_mover
	jogador.olhar(controles.consumir_olhar())
	maos.aplicar_pose(jogador.pose, delta)
	controles.carga_salto = jogador.carga if jogador.estado == Atleta.Estado.CARREGANDO else -1.0
	controles.renomear_botao(&"acao", _rotulo_acao())
	_atualizar_botoes_levantamento()
	_atualizar_botao_pedir()
	feedback.atualizar(_dt_real, delta, Sessao.ajudas_visuais)
	_atualizar_camera_lenta()
	_atualizar_guia_bola()
	_atualizar_marcadores()
	controles.destaque = &"acao" if (_acao_sugerida() != &"" or _jogador_sacando()) else &""
	_tempo_msg -= delta
	_rotulo_msg.modulate.a = clampf(_tempo_msg * 2.0, 0.0, 1.0)
	if _rotulo_fps.visible:
		_rotulo_fps.text = "%d fps" % Engine.get_frames_per_second()


func _criar_marcadores(mundo: Node) -> void:
	_marcador = MarcadorAlvo.new()
	mundo.add_child(_marcador)
	for i in Modo4x4.NOMES_LEVANTAMENTO.size():
		var m := MarcadorAlvo.new()
		m.cor = COR_OPCAO
		mundo.add_child(m)
		_marcadores_lev.append(m)


## Mostra no chão para onde a bola vai com a ação do momento (saque, ataque, manchete ou toque).
func _atualizar_marcadores() -> void:
	for m in _marcadores_lev:
		m.esconder()
	var c := modo.contexto
	if Sessao.autojogo or c.fase == ContextoJogo.Fase.PONTO or c.fase == ContextoJogo.Fase.PREPARANDO_SAQUE:
		_marcador.esconder()
		return
	if _jogador_sacando():
		var alvo := jogador.ponto_mirado(quadra)
		_marcador.mostrar(alvo, "SAQUE")
		if modo.saque_lancado():
			_marcador.limpar_arco()
		else:
			_atualizar_arco_saque(alvo)
		return
	if not jogador.no_chao() and (modo.acao_armada_jogador == Atleta.Acao.ATAQUE or _salto_de_ataque):
		_marcador.mostrar(jogador.ponto_mirado(quadra), _texto_ataque())
		return
	# Daqui para baixo são ajudas de leitura (o jogador pode desligar no menu); a mira do saque e
	# do ataque continua sempre.
	if not Sessao.ajudas_visuais:
		_marcador.esconder()
		return
	if jogador.no_chao() and _hora_de_bloquear():
		_marcador.mostrar(_ponto_bloqueio(), "BLOQUEIO")
		return
	var sugerida := _acao_sugerida()
	if sugerida == &"toque" or (sugerida == &"manchete" and c.toques_de(jogador.lado) == 1 and
			c.papel(jogador) == ContextoJogo.Papel.LEVANTADOR):
		_mostrar_opcoes_toque()
	elif sugerida == &"manchete":
		var passa := c.toques_de(jogador.lado) >= 2
		_marcador.mostrar(modo.alvo_jogador(Atleta.Acao.MANCHETE), "OUTRO LADO" if passa else "LEVANTADOR")
	elif sugerida == &"ataque" and jogador.no_chao() and c.lado_posse == jogador.lado:
		_marcador.mostrar(jogador.ponto_mirado(quadra), "3º TOQUE")
	elif c.toques_de(jogador.lado) == 1 and c.lado_posse == jogador.lado and modo.pode_pedir_bola():
		# Time vai levantar: mostra onde o atacante começa a passada (transição para o ataque).
		var f := modo.formacao
		_marcador.mostrar(f.posicao(f.transicao, c.papel(jogador), jogador.lado), "IR ATACAR")
	else:
		_marcador.esconder()


## Texto do marcador de mira do ataque: golpe e força escolhidos + direção lida da mira
## (DIAGONAL, PARALELA, MEIO ou FORA!).
func _texto_ataque() -> String:
	var op: OpcoesAtaque
	if modo.golpe_automatico:
		op = modo.golpe_pela_mira(jogador.ponto_mirado(quadra))
	else:
		op = OpcoesAtaque.com(OpcoesAtaque.FORCAS[modo.forca_ataque_jogador], modo.finta_jogador,
			modo.efeito_jogador, modo.golpe_jogador)
	if op.finta:
		return "FINTA"
	var t: String = OpcoesAtaque.NOMES_GOLPE[int(op.golpe)]
	if op.golpe == OpcoesAtaque.Golpe.EXPLORAR:
		return t + " · MÃO DE FORA"
	if op.golpe == OpcoesAtaque.Golpe.CORTADA and not modo.golpe_automatico:
		t = OpcoesAtaque.NOMES_FORCA[modo.forca_ataque_jogador]
	return t + " · " + direcao_ataque(jogador.posicao_fisica(), jogador.ponto_mirado(quadra))


## Nome da direção de um ataque saindo de 'origem' para 'alvo' (no chão do outro lado).
func direcao_ataque(origem: Vector3, alvo: Vector3) -> String:
	if not quadra.ponto_dentro(alvo, 0.0):
		return "FORA!"
	var hw := quadra.meia_largura()
	var dx := alvo.x - origem.x
	var cruzou := absf(origem.x) > hw * LIMITE_PONTA_ATAQUE and signf(dx) != signf(origem.x) \
		and absf(dx) > hw * LIMITE_DIAGONAL_ATAQUE
	if cruzou:
		return "DIAGONAL"
	if absf(alvo.x) > hw * LIMITE_PARALELA_ATAQUE and signf(alvo.x) == signf(origem.x):
		return "PARALELA"
	return "MEIO"


## Levantamento: mostra os 4 alvos; o escolhido pelo olhar fica dourado com o nome.
func _mostrar_opcoes_toque() -> void:
	if modo.toque_passa_bola():
		_marcador.mostrar(jogador.ponto_mirado(quadra), "OUTRO LADO")
		return
	var opcoes := modo.opcoes_levantamento()
	if modo.escolha_levantamento >= 0:
		var escolhido := modo.indice_levantamento()
		_marcador.mostrar(opcoes[escolhido], Modo4x4.NOMES_LEVANTAMENTO[escolhido].to_upper())
		return
	# Levantamento livre: o alvo segue o olhar; as pontas aparecem como referência.
	var alvo := modo.alvo_levantamento_livre()
	for i in [Modo4x4.LEV_ESQUERDA, Modo4x4.LEV_DIREITA]:
		if opcoes[i].distance_to(alvo) > 1.0:
			_marcadores_lev[i].mostrar(opcoes[i])
	var ap := modo.apice_levantamento(bola.fisica.posicao, alvo)
	var ctl := controles_cfg.apices_levantamento
	var nome: String = NOMES_ALTURA[0] if ap < lerpf(ctl[0], ctl[1], 0.5) else \
		(NOMES_ALTURA[1] if ap < lerpf(ctl[1], ctl[2], 0.5) else NOMES_ALTURA[2])
	_marcador.mostrar(alvo, "LEVANTAR · " + nome)


## Anel em volta da bola (sempre do tamanho legível) com a distância até a mão e, se a bola
## está fora da tela, uma seta na borda apontando para onde ela está. Fica dourado quando a bola
## já está ao alcance da ação do momento. Faz parte das ajudas visuais (liga/desliga no menu).
func _atualizar_guia_bola() -> void:
	var c := modo.contexto
	var em_jogo := bola.ativa and (c.fase == ContextoJogo.Fase.BOLA_EM_JOGO or
		(c.fase == ContextoJogo.Fase.SAQUE and modo.saque_lancado()))
	if Sessao.autojogo or not Sessao.ajudas_visuais or not em_jogo:
		_guia.esconder()
		return
	var cam := pipeline.camera_bola
	var p := bola.fisica.posicao
	var tela := get_viewport().get_visible_rect().size / Vector2(pipeline.viewport_bola.size)
	var centro := cam.unproject_position(p) * tela
	var lado := cam.global_transform.basis.x * bola.fisica.raio()
	var raio_px := absf((cam.unproject_position(p + lado) * tela).x - centro.x) * bola.escala_visual
	var acao := _acao_do_guia()
	var alcance := false
	var dist := -1.0
	if acao != Atleta.Acao.NENHUMA:
		alcance = modo.contato.qualidade(jogador, acao, p) >= 0.0
		dist = p.distance_to(jogador.ponto_contato(acao))
	_guia.atualizar(centro, raio_px, cam.is_position_behind(p), alcance, dist)


## Ação cujo alcance o guia mostra: a armada; senão a do botão de ação (no ar: a cortada).
func _acao_do_guia() -> Atleta.Acao:
	if modo.acao_armada_jogador != Atleta.Acao.NENHUMA:
		return modo.acao_armada_jogador
	if not jogador.no_chao():
		return Atleta.Acao.ATAQUE
	match _id_acao():
		&"toque": return Atleta.Acao.TOQUE
		&"manchete": return Atleta.Acao.MANCHETE
	return Atleta.Acao.NENHUMA


## Câmera lenta enquanto a cortada está armada no ar (dá tempo de mirar).
func _atualizar_camera_lenta() -> void:
	if Sessao.autojogo:
		return  # simulação acelerada controla o tempo sozinha
	if _pausa_impacto > 0.0:
		_pausa_impacto -= _dt_real
		Engine.time_scale = controles_cfg.escala_pausa_impacto if _pausa_impacto > 0.0 else 1.0
		return
	var armada := modo.acao_armada_jogador
	var alvo := 1.0
	# Desligada nas configurações, ou o jogador caído/mergulhando: tempo normal.
	if not Sessao.camera_lenta or jogador.estado == Atleta.Estado.CAIDO or jogador.estado == Atleta.Estado.PEIXINHO:
		armada = Atleta.Acao.NENHUMA
	if armada == Atleta.Acao.ATAQUE:
		alvo = controles_cfg.camera_lenta
	elif (armada == Atleta.Acao.TOQUE or armada == Atleta.Acao.MANCHETE) and bola.ativa \
			and modo.contexto.fase == ContextoJogo.Fase.BOLA_EM_JOGO:
		alvo = controles_cfg.camera_lenta_toque  # dá tempo de ajustar a mira da bola que chega
	var passo := controles_cfg.transicao_camera_lenta * _dt_real
	Engine.time_scale = move_toward(Engine.time_scale, alvo, passo)


var _ultimo_tick_us := 0


## Tempo real desde o último quadro (o `delta` do _process encolhe na câmera lenta).
func _delta_real() -> float:
	var agora := Time.get_ticks_usec()
	var d := 0.0 if _ultimo_tick_us == 0 else float(agora - _ultimo_tick_us) / 1e6
	_ultimo_tick_us = agora
	return minf(d, 0.1)


func _exit_tree() -> void:
	if not Sessao.autojogo:
		Engine.time_scale = 1.0


## Sugere (com o botão pulsando) a ação quando a bola vai cair perto de você.
## Ajuda a aprender os botões; não joga por você.
func _acao_sugerida() -> StringName:
	var c := modo.contexto
	if _jogador_sacando():
		return &"ataque"
	if c.fase != ContextoJogo.Fase.BOLA_EM_JOGO or (c.chamada != null and c.chamada != jogador):
		return &""
	if not jogador.no_chao():
		return &"ataque"
	if _hora_de_bloquear():
		return &"ataque"
	var queda := c.previsao_ponto
	if ContextoJogo.lado_do_ponto(queda) != jogador.lado:
		return &""
	var p := jogador.posicao_fisica()
	if Vector2(queda.x - p.x, queda.z - p.z).length() > 2.5:
		return &""
	if c.ultimo_toque == jogador:
		return &""  # acabou de tocar: não pode tocar de novo
	if c.toques_de(jogador.lado) == 1 and c.papel(jogador) == ContextoJogo.Papel.LEVANTADOR:
		return &"toque"
	if c.toques_de(jogador.lado) == 2:
		return &"ataque"
	return &"manchete"


func _mostrar_resumo(r: Dictionary) -> void:
	_partida_acabou = true
	_botao_pausa.visible = false
	var venceu: bool = r["vencedor"] == Modo4x4.LADO_JOGADOR
	var est := modo.estatisticas
	var id: int = jogador.id_jogador
	var nosso := []
	var deles := []
	for a in modo.contexto.atletas:
		(nosso if a.lado == jogador.lado else deles).append(a.id_jogador)
	var resumo := est.resumo_jogador(id)
	var dificuldade: String = ["iniciante", "intermediário", "avançado"][Sessao.dificuldade]
	Historico.new().adicionar_sessao(Historico.sessao_de(resumo, "4x4",
		modo.nome_papel_jogador(), dificuldade, r["placar"], venceu))
	var tela := TelaResumo.new()
	_camada.add_child(tela)
	tela.mostrar(resumo, {"nosso": est.resumo_time(nosso), "adversario": est.resumo_time(deles)},
		r["placar"], venceu, est.ponto_mais_fraco(id))
	tela.jogar_de_novo.connect(func(): get_tree().reload_current_scene())
	tela.menu.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	controles.visible = false
	if som != null:
		som.parar_ambiente()
