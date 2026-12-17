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
## Botões que estão segurados agora (pelos sinais de apertar/soltar).
var _segurados := {}
var _carregando_saque := false
var _forca_saque := 0.0
var _barra: BarraForca
var _arco_cache := [-1, Vector3.INF, -1.0]  # tipo, alvo, força do último arco calculado
var _dt_real := 0.0
## Marcadores no chão: para onde a bola vai (principal) e as opções de levantamento.
var _marcador: MarcadorAlvo
var _marcadores_lev: Array[MarcadorAlvo] = []
## Botões de escolha do levantamento: id, texto, posição (a partir do canto inferior direito).
const BOTOES_LEV := [
	[&"lev_frente", "FRENTE", Vector2(443, 440)], [&"lev_costas", "COSTAS", Vector2(331, 440)],
	[&"lev_passar", "2ª BOLA", Vector2(219, 440)], [&"lev_altura", "MÉDIA", Vector2(95, 440)]]
const RAIO_BOTAO_LEV := 46.0
## Botões de tipo de saque (aparecem antes do lançamento).
const BOTOES_SAQUE := [
	[&"saque_baixo", "BAIXO", Vector2(319, 440)], [&"saque_cima", "CIMA", Vector2(207, 440)],
	[&"saque_viagem", "VIAGEM", Vector2(95, 440)]]
const TIPO_POR_BOTAO := {&"saque_baixo": TipoSaque.Tipo.POR_BAIXO,
	&"saque_cima": TipoSaque.Tipo.FLUTUANTE, &"saque_viagem": TipoSaque.Tipo.VIAGEM}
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
const FRACAO_VEL_BLOQUEIO := 0.35
## Distância da rede (m) do marcador de bloqueio.
const DIST_MARCADOR_BLOQUEIO := 0.5
const COR_OPCAO := Color(0.78, 0.82, 0.95, 0.55)
var _tempo_msg := 0.0
var _camada: CanvasLayer


func _ready() -> void:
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
	_criar_marcadores(mundo)
	_criar_interface()
	feedback = FeedbackJogo.new()
	add_child(feedback)
	feedback.configurar(modo, jogador, bola, quadra, pipeline, mundo, _camada)
	_mostrar("Você é o %s — bom jogo!" % modo.nome_papel_jogador().to_lower(), 3.0)
	modo.iniciar()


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
	controles.adicionar_botao(&"saltar", "SALTAR", Vector2(105, 115), 72)
	controles.adicionar_botao(&"manchete", "MANCHETE", Vector2(270, 82), 54)
	controles.adicionar_botao(&"toque", "TOQUE", Vector2(250, 235), 52)
	controles.adicionar_botao(&"ataque", "ATAQUE", Vector2(105, 290), 56)
	controles.adicionar_botao(&"peixinho", "PEIXINHO", Vector2(420, 72), 46)
	controles.adicionar_botao(&"chamar", "MINHA!", Vector2(400, 200), 40)
	# Escolhas do levantamento (aparecem só na hora de levantar).
	for i in BOTOES_LEV.size():
		var b: Array = BOTOES_LEV[i]
		controles.adicionar_botao(b[0], b[1], b[2], RAIO_BOTAO_LEV)
		controles.definir_visivel(b[0], false)
	for b in BOTOES_SAQUE:
		controles.adicionar_botao(b[0], b[1], b[2], RAIO_BOTAO_LEV)
		controles.definir_visivel(b[0], false)
	controles.botao_apertado.connect(_ao_apertar)
	controles.botao_solto.connect(_ao_soltar)


	_rotulo_msg = _rotulo(26, COR_OURO)
	_rotulo_msg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_rotulo_msg.position.y = 70
	_camada.add_child(_rotulo_msg)
	_barra = BarraForca.new()
	_barra.visible = false
	_camada.add_child(_barra)
	_rotulo_fps = _rotulo(16, Color(0.8, 0.85, 1.0))
	_rotulo_fps.position = Vector2(12, 10)
	_rotulo_fps.visible = grafico.mostrar_fps or OS.is_debug_build()
	_camada.add_child(_rotulo_fps)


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


func _ao_apertar(id: StringName) -> void:
	_segurados[id] = true
	match id:
		&"saltar": jogador.segurando_salto = true
		&"manchete": modo.armar_jogador(Atleta.Acao.MANCHETE)
		&"toque": modo.armar_jogador(Atleta.Acao.TOQUE)
		&"saque_baixo", &"saque_cima", &"saque_viagem":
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


func _ao_soltar(id: StringName) -> void:
	_segurados.erase(id)
	if id == &"ataque" and _carregando_saque:
		_carregando_saque = false
		modo.jogador_soltar_saque(jogador.ponto_mirado(quadra), _forca_saque)
		return
	# Soltar ATAQUE sempre solta o salto (a menos que o dedo ainda esteja no SALTAR):
	# assim nada fica "segurando" sem dedo (ex.: depois de um peixinho no meio da carga).
	if id == &"saltar" or (id == &"ataque" and not _segurados.has(&"saltar")):
		jogador.segurando_salto = false


func _ao_saltar(_impulso: float) -> void:
	if _salto_de_ataque:
		_armar_no_ar()


func _ao_aterrissar() -> void:
	_salto_de_ataque = false
	if jogador.acao == Atleta.Acao.BLOQUEIO:
		jogador.encerrar_acao()  # o bloqueio acaba quando os pés voltam ao chão


## Adversário com a bola no 2º/3º toque e o jogador perto da rede: hora de bloquear.
func _hora_de_bloquear() -> bool:
	var c := modo.contexto
	return c.fase == ContextoJogo.Fase.BOLA_EM_JOGO and c.lado_posse == -jogador.lado \
		and c.toques_lado >= 2 and absf(jogador.posicao_fisica().z) < DIST_REDE_BLOQUEIO * 1.5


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
	for b in BOTOES_SAQUE:
		controles.definir_visivel(b[0], antes)
		var marcado: bool = TIPO_POR_BOTAO[b[0]] == modo.tipo_saque_jogador
		controles.renomear_botao(b[0], ("✓ " + b[1]) if marcado else b[1])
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
	return (c.toques_lado == 1 and c.papel(jogador) == ContextoJogo.Papel.LEVANTADOR) \
		or _acao_sugerida() == &"toque"


func _atualizar_botoes_levantamento() -> void:
	var mostrar := _hora_de_levantar()
	for b in BOTOES_LEV:
		controles.definir_visivel(b[0], mostrar)
	if not mostrar:
		return
	for id in ESCOLHA_POR_BOTAO:
		var nome: String = BOTOES_LEV.filter(func(x): return x[0] == id)[0][1]
		var marcado: bool = modo.escolha_levantamento == ESCOLHA_POR_BOTAO[id]
		controles.renomear_botao(id, ("✓ " + nome) if marcado else nome)
	controles.renomear_botao(&"lev_altura", NOMES_ALTURA[modo.altura_levantamento])


## No ar: bloqueio se o adversário está com a bola e o jogador está na rede sem passada
## (mãos sobem já); senão a cortada fica armada. Só vale no salto (não no peixinho).
func _armar_no_ar() -> void:
	if jogador.estado != Atleta.Estado.AR or jogador.acao == Atleta.Acao.BLOQUEIO:
		return
	if _vai_bloquear():
		jogador.iniciar_acao(Atleta.Acao.BLOQUEIO)
	else:
		modo.armar_jogador(Atleta.Acao.ATAQUE)


## O botão de ataque vira BLOQUEIO: perto da rede, parado (ou sem passada) e a bola é do adversário.
func _vai_bloquear() -> bool:
	return _perto_rede_parado() and modo.contexto.lado_posse == -jogador.lado \
		and modo.contexto.fase == ContextoJogo.Fase.BOLA_EM_JOGO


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


func _mostrar(texto: String, duracao := 2.5) -> void:
	_rotulo_msg.text = texto
	_tempo_msg = duracao


func _process(delta: float) -> void:
	_dt_real = _delta_real()
	if jogador.estado == Atleta.Estado.CHAO and not _segurados.has(&"ataque"):
		_salto_de_ataque = false  # ex.: reposicionado entre rallies sem aterrissar
	_atualizar_saque()
	jogador.entrada_mover = controles.vetor_mover
	jogador.olhar(controles.consumir_olhar())
	maos.aplicar_pose(jogador.pose, delta)
	controles.carga_salto = jogador.carga if jogador.estado == Atleta.Estado.CARREGANDO else -1.0
	controles.renomear_botao(&"ataque", "SACAR" if _jogador_sacando() else
		("BLOQUEIO" if _vai_bloquear() else "ATAQUE"))
	_atualizar_botoes_levantamento()
	feedback.atualizar(_dt_real, delta, Sessao.ajudas_visuais)
	_atualizar_camera_lenta()
	_atualizar_marcadores()
	controles.destaque = _acao_sugerida()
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
		_marcador.mostrar(jogador.ponto_mirado(quadra), "ATAQUE")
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
	if sugerida == &"toque" or (sugerida == &"manchete" and c.toques_lado == 1 and
			c.papel(jogador) == ContextoJogo.Papel.LEVANTADOR):
		_mostrar_opcoes_toque()
	elif sugerida == &"manchete":
		var passa := c.toques_lado >= 2
		_marcador.mostrar(modo.alvo_jogador(Atleta.Acao.MANCHETE), "OUTRO LADO" if passa else "LEVANTADOR")
	elif sugerida == &"ataque" and jogador.no_chao() and c.lado_posse == jogador.lado:
		_marcador.mostrar(jogador.ponto_mirado(quadra), "3º TOQUE")
	else:
		_marcador.esconder()


## Levantamento: mostra os 4 alvos; o escolhido pelo olhar fica dourado com o nome.
func _mostrar_opcoes_toque() -> void:
	if modo.toque_passa_bola():
		_marcador.mostrar(jogador.ponto_mirado(quadra), "OUTRO LADO")
		return
	var opcoes := modo.opcoes_levantamento()
	var escolhido := modo.indice_levantamento()
	for i in opcoes.size():
		if i != escolhido and i != Modo4x4.LEV_FUNDO:  # bola de fundo: ninguém ataca no 4x4
			_marcadores_lev[i].mostrar(opcoes[i])
	_marcador.mostrar(opcoes[escolhido], Modo4x4.NOMES_LEVANTAMENTO[escolhido].to_upper())


## Câmera lenta enquanto a cortada está armada no ar (dá tempo de mirar).
func _atualizar_camera_lenta() -> void:
	if Sessao.autojogo:
		return  # simulação acelerada controla o tempo sozinha
	var lenta := modo.acao_armada_jogador == Atleta.Acao.ATAQUE
	var alvo := controles_cfg.camera_lenta if lenta else 1.0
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
	if c.toques_lado == 1 and c.papel(jogador) == ContextoJogo.Papel.LEVANTADOR:
		return &"toque"
	if c.toques_lado == 2:
		return &"ataque"
	return &"manchete"


func _mostrar_resumo(r: Dictionary) -> void:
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
