## Partida 4x4: 1 levantador fixo na rede + 3 no fundo (pontas e líbero), sem rotação.
## Orquestra a ordem de cada passo fixo (120 Hz):
##   cérebros dos bots → atletas → bola → contatos → árbitro.
class_name Modo4x4
extends Node

signal mensagem(texto: String, duracao: float)
signal placar_mudou(texto: String)
signal partida_acabou(resumo: Dictionary)
## Um set terminou numa partida de 3 ou 5 (placar de sets do ponto de vista do jogador).
signal set_acabou(vencedor: int, sets_nosso: int, sets_deles: int)
signal contato_feito(atleta: Atleta, acao: Atleta.Acao, qualidade: float)
## Jogadas que merecem som/efeito/animação especial. `tipo` (StringName):
##   &"finta" (toque macio por cima do bloqueio), &"cortada_forte", &"bloqueio_ponto" (bloqueio fechado,
##   bola de volta no chão), &"bloqueio_toque" (bola tocou no bloqueio), &"bloqueio_quebrado" (ataque
##   passou por um bloqueio e deu ponto; sai no ponto), &"levantamento", &"segunda" (levantador/2º toque
##   mandou para o outro lado), &"recepcao", &"saque".
## `posicao` = onde a bola estava. Detalhes do golpe em `ultimo_res` (força, finta, efeito...).
signal jogada_especial(tipo: StringName, atleta: Atleta, posicao: Vector3)
## Ponto marcado, com o que a interface precisa para explicar o lance.
## tipo_ultimo/lado_ultimo: último toque (Arbitro.Tipo e lado); ponto_chao: onde a bola caiu.
signal ponto_marcado(vencedor: int, motivo: int, descricao: String, tipo_ultimo: int, lado_ultimo: int,
	ponto_chao: Vector3)

const LADO_JOGADOR := 1
## Pausas (s) entre os momentos do rally.
const PAUSA_PONTO := 2.2
const PAUSA_PREPARACAO := 1.6
## Pausa (s) depois do ponto que fecha um set.
const PAUSA_FIM_SET := 4.0
## Atraso máximo (s) da comemoração/lamento de cada atleta depois do ponto (reação em cascata).
const ATRASO_MAX_REACAO_S := 0.25
## Quanto tempo (s) fica o aviso de que o jogador apertou cedo demais.
const AVISO_CEDO_S := 1.2
## Cortada acima desta velocidade da bola (m/s) conta como "cortada forte" (som/efeito).
const VEL_CORTADA_FORTE_MS := 20.0
## EXPLORAR: bloqueador até esta distância lateral (m) da bola serve de alvo; mira nesta fração
## da meia largura das mãos (a ponta dos dedos de fora).
const DIST_MAX_BLOQUEIO_EXPLORAR_M := 2.2
const FRACAO_MAO_EXPLORAR := 0.85
## Se a bola passou a menos disso (m) da mão sem entrar no alcance, o aviso é "Longe!" e não "Cedo!".
const DIST_AVISO_LONGE_M := 2.0
## Previsão para o ímã de posição: até onde simular (s), passo (s) e de quanto em quanto tempo refazer (s).
const PREVISAO_IMA_MAX_S := 2.5
const PREVISAO_IMA_PASSO_S := 0.02
const INTERVALO_IMA_S := 0.05
## Onde fica o árbitro (som do apito): na lateral, alto, na linha da rede.
const POS_ARBITRO := Vector3(-6.0, 2.6, 0.0)
## Distância entre dois passos ouvidos (m) e intensidade do passo parado/correndo.
const METROS_POR_PASSO := 0.8
const INTENSIDADE_PASSO_MIN := 0.25
const INTENSIDADE_PASSO_MAX := 0.6
## Velocidade da bola contra o chão (m/s) que dá o quique mais forte.
const VEL_QUIQUE_FORTE := 12.0
const PAPEIS := [ContextoJogo.Papel.LEVANTADOR, ContextoJogo.Papel.PONTA_ESQUERDA,
	ContextoJogo.Papel.PONTA_DIREITA, ContextoJogo.Papel.LIBERO]
const NOMES_PAPEL := ["Levantador", "Ponta esquerda", "Ponta direita", "Líbero"]
const DIFICULDADES := ["res://data/bot_iniciante.tres", "res://data/bot_intermediario.tres",
	"res://data/bot_avancado.tres"]

var quadra: ConfigQuadra
var config_bola: ConfigBola
var regras: ConfigRegras
var contato_cfg: ConfigContato
var formacao: Formacao4x4
var config_bot: ConfigBot
## Atributos, humores e cansaço dos atletas.
var perfis: ConfigPerfis
## Último atacante do rally (para o aproveitamento que o levantador INSEGURO usa).
var _ultimo_atacante: Atleta

var contexto := ContextoJogo.new()
var arbitro: Arbitro
var placar: Placar
var estatisticas := Estatisticas.new()
var registro: RegistroEstatisticas
var contato: Contato
var bola: Bola
var jogador: AtletaJogador
var cerebros := {}  # Atleta -> CerebroBot
var corpos := {}  # Atleta -> CorpoAtleta
var tempo := 0.0

var _res := Contato.Resultado.new()
## Resultado do último contato (leitura para efeitos/sons/animações).
var ultimo_res: Contato.Resultado:
	get: return _res
## Havia bloqueio adversário no ar quando o último ataque foi batido? (para "bloqueio quebrado")
var _bloqueio_no_ataque := false
## Escolhas do jogador para o ataque (botões pequenos): índice da força, finta ligada e efeito.
var forca_ataque_jogador := OpcoesAtaque.FORCAS.size() - 1
var finta_jogador := false
var efeito_jogador: OpcoesAtaque.Efeito = OpcoesAtaque.Efeito.RETO
var golpe_jogador: OpcoesAtaque.Golpe = OpcoesAtaque.Golpe.CORTADA
## Sem botões: golpe e finta saem da mira (curta = finta, ângulo fechado = corte, na mão de
## fora do bloqueio = explorar, senão cortada forte). false = usa as variáveis acima.
var golpe_automatico := true
## Altura do levantamento pela distância até o alvo (false = usa altura_levantamento).
var altura_automatica := true

var _pausa := 0.0
var _pausa_extra_set := false
var _proxima_fase := ContextoJogo.Fase.PREPARANDO_SAQUE
var _mundo: Node
## Carregando o saque do jogador: true depois de lançar a bola.
var _jogador_lancou := false
## Ataque "armado" do jogador: no ar, a batida sai sozinha no melhor ponto (quando a qualidade para de subir).
var acao_armada_jogador := Atleta.Acao.NENHUMA
var _q_armada := -1.0
var _janela_armada := 0.0
var _dist_min_armada := INF
## Previsão (cacheada) de onde a bola chega à altura da mão armada: alimenta o ímã de posição.
var _sim_ima: FisicaBola
var _t_ima := 0.0
var _chegada_ima := {}
var _jogador_passou := false
## Saque do jogador: tipo escolhido (TipoSaque.Tipo), alvo, força e relógio do lançamento.
var tipo_saque_jogador := TipoSaque.Tipo.FLUTUANTE
var _saque_humano_ativo := false
var _alvo_saque := Vector3.ZERO
var _forca_saque := 0.0
var _t_saque := 0.0
var _t_carga_saque := -1.0
var _t_salto_saque := -1.0
## Escolhas do jogador para o levantamento (zeradas a cada toque): alvo (-1 = pelo olhar,
## ou um LEV_*), altura (0 rápida, 1 média, 2 alta).
var escolha_levantamento := -1
var altura_levantamento := 1
## Sons da partida (opcional: a simulação sem tela roda sem som).
var som: SomJogo
## Posição de cada time na ordem de saque e o lado que sacou o rally anterior.
var _indice_saque := {1: -1, -1: -1}
var _lado_saque_anterior := 0
var _chamada_anterior: Atleta
var _passos_acumulados := {}  # Atleta -> metros andados desde o último passo


## Falas dos jogadores (só quando há som).
var vozes: VozesJogadas


func configurar(mundo: Node, cfg_quadra: ConfigQuadra, cfg_bola: ConfigBola, jogador_atleta: AtletaJogador,
		a_bola: Bola) -> void:
	_mundo = mundo
	quadra = cfg_quadra
	config_bola = cfg_bola
	jogador = jogador_atleta
	bola = a_bola
	bola.passo_automatico = false
	regras = (load(Sessao.regras_caminho) as ConfigRegras).duplicate()
	regras.sets_para_vencer = (Sessao.sets_partida + 1) / 2  # melhor de 1, 3 ou 5
	perfis = load("res://data/perfis_padrao.tres")
	contato_cfg = load("res://data/contato_padrao.tres")
	formacao = load("res://data/formacao_4x4.tres")
	config_bot = load(DIFICULDADES[Sessao.dificuldade])
	contato = Contato.new(contato_cfg, config_bola, quadra)
	arbitro = Arbitro.new(regras, quadra)
	placar = Placar.new(regras, LADO_JOGADOR)
	arbitro.ponto.connect(_ao_ponto)
	placar.partida_terminada.connect(_ao_fim_partida)
	placar.set_terminado.connect(_ao_fim_set)
	contexto.quadra = quadra
	contexto.regras = regras
	contexto.fisica = bola.fisica
	_criar_times()
	_conectar_sons_atletas()
	if som != null:
		vozes = VozesJogadas.new(self, som)
	registro = RegistroEstatisticas.new(estatisticas, contexto, formacao, jogador, cerebros)
	for a in contexto.atletas:
		a.saltou.connect(func(_i): registro.ao_salto(a))


# ---------------- Montagem ----------------

func _criar_times() -> void:
	var id := 0
	for lado in [LADO_JOGADOR, -LADO_JOGADOR]:
		for papel in PAPEIS:
			var e_jogador: bool = lado == LADO_JOGADOR and papel == Sessao.papel_jogador
			var a: Atleta = jogador if e_jogador else _criar_bot(lado, papel, id)
			a.lado = lado
			a.id_jogador = id
			a.set_physics_process(false)
			_limitar_ao_lado(a)
			contexto.atletas.append(a)
			contexto.papeis[id] = papel
			id += 1
	# Jogador: atributos escolhidos nas configurações (cópia do corpo, o arquivo fica intacto).
	jogador.config = jogador.config.duplicate()
	jogador.perfil = PerfilAtleta.do_jogador()
	jogador.perfil.aplicar(jogador.config, perfis, true)
	for a in contexto.atletas:
		a.preparar_cansaco(perfis)
		if a != jogador or Sessao.autojogo:
			var cfg_humor := config_bot if a == jogador else a.perfil.config_bot(config_bot, perfis, contexto.papel(a))
			cerebros[a] = CerebroBot.new(a, contexto, cfg_humor, formacao)
			contexto.configs_bot[a] = cfg_humor
	jogador.controlado_por_bot = Sessao.autojogo
	# No modo Assistir ninguém está em 1ª pessoa: o atleta do "jogador" também precisa de corpo.
	if Sessao.modo_assistir and not corpos.has(jogador):
		var corpo := CorpoAtleta.new()
		jogador.add_child(corpo)
		var ap_j := _aparencia(jogador.lado, Sessao.papel_jogador, jogador.id_jogador)
		jogador.perfil.aplicar_aparencia(ap_j, perfis)
		corpo.configurar(jogador.config, ap_j)
		corpo.criar_oclusores()
		corpos[jogador] = corpo
	# O cérebro define limites próprios; os do jogo (rede e invasão) valem por cima.
	for a in contexto.atletas:
		_limitar_ao_lado(a)


func _criar_bot(lado: int, papel: int, id: int) -> Atleta:
	var a := Atleta.new()
	a.perfil = PerfilAtleta.sortear(papel, perfis, 5000 + id * 31 + Sessao.dificuldade + Sessao.semente_partida * 97)
	a.config = _config_bot_atleta(papel, id)
	a.perfil.aplicar(a.config, perfis, false, papel)
	a.alcance_extra_ataque = config_bot.alcance_extra_ataque_bot
	_mundo.add_child(a)
	var corpo := CorpoAtleta.new()
	a.add_child(corpo)
	var ap := _aparencia(lado, papel, id)
	a.perfil.aplicar_aparencia(ap, perfis)
	corpo.configurar(a.config, ap)
	corpo.criar_oclusores()
	corpos[a] = corpo
	return a


## Bots com alturas e impulsões variadas e plausíveis para o papel.
func _config_bot_atleta(papel: int, id: int) -> ConfigAtleta:
	var c := ConfigAtleta.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + id
	# Altura e impulsão vêm do perfil sorteado (PerfilAtleta.aplicar).
	# Passada de verdade: a "pisada" final é curta e o corpo não freia tanto antes de subir.
	c.tempo_carga_max = config_bot.tempo_carga_bot
	c.fator_vel_carregando = config_bot.fator_vel_carregando_bot
	c.tecnica = config_bot.tecnica
	c.ataque_kmh_max = config_bot.ataque_kmh
	c.destro = rng.randf() > 0.15
	return c


const CABELOS := [Color("2a2220"), Color("4a3426"), Color("1b1b22"), Color("6b4a2e"), Color("c9a25a")]
const PELES := [Color("e8c4a6"), Color("c99a7c"), Color("a8765a"), Color("7a5238")]


func _aparencia(lado: int, papel: int, id: int) -> AparenciaAtleta:
	var ap := AparenciaAtleta.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + id * 13
	if lado == LADO_JOGADOR:
		ap.cor_camiseta = Color("2c3a5e")
		ap.cor_short = Color("1d2440")
		ap.cor_detalhe = Color("d9b45a")
	else:
		ap.cor_camiseta = Color("b9bfcc")
		ap.cor_short = Color("4d5466")
		ap.cor_detalhe = Color("6d86b8")
	ap.numero = [3, 7, 10, 12, 5, 9, 14, 1][id % 8]
	ap.cor_pele = PELES[rng.randi() % PELES.size()]
	ap.cor_cabelo = CABELOS[rng.randi() % CABELOS.size()]
	ap.estilo_cabelo = rng.randi() % 5
	ap.meias_longas = rng.randf() > 0.6
	if papel == ContextoJogo.Papel.LIBERO:
		ap.cor_camiseta = ap.cor_detalhe.darkened(0.15)  # líbero com camisa diferente
	return ap


func _limitar_ao_lado(a: Atleta) -> void:
	# Do próprio lado (até a linha central) e até a zona livre.
	var fundo := quadra.meio_comprimento() + quadra.zona_livre_fundo - 0.3
	var larg := quadra.meia_largura() + quadra.zona_livre_lateral - 0.3
	# Pode passar um pouco da linha central: assim a invasão (e o toque na rede) podem acontecer.
	var passa := regras.passagem_maxima_linha_m
	if a != jogador or Sessao.autojogo:
		# Bots não sabem desviar da rede: o corpo deles para antes dela (só o humano pode errar).
		passa = -(regras.raio_corpo_rede_m + regras.folga_bot_rede_m)
	if a.lado > 0:
		a.definir_limites(AABB(Vector3(-larg, 0, -passa), Vector3(larg * 2.0, 10, fundo + passa)))
	else:
		a.definir_limites(AABB(Vector3(-larg, 0, -fundo), Vector3(larg * 2.0, 10, fundo + passa)))


func nome_papel_jogador() -> String:
	return NOMES_PAPEL[Sessao.papel_jogador]


# ---------------- Fluxo ----------------

func iniciar() -> void:
	_preparar_saque()


func _preparar_saque() -> void:
	contexto.fase = ContextoJogo.Fase.PREPARANDO_SAQUE
	contexto.lado_sacador = placar.sacador
	contexto.sacador = _escolher_sacador(placar.sacador)
	contexto.ultimo_toque = null
	contexto.toques_lado = 0
	contexto.chamada = null
	contexto.pedido_bola = null
	contexto.lado_posse = placar.sacador
	_posicionar_todos()
	_jogador_lancou = false
	_saque_humano_ativo = false
	escolha_levantamento = -1
	bola.segurar(_mao_do_sacador())
	_pausa = PAUSA_PREPARACAO
	_proxima_fase = ContextoJogo.Fase.SAQUE
	placar_mudou.emit(placar.texto_placar())
	if contexto.sacador == jogador:
		mensagem.emit("Seu saque: escolha o tipo, mire e SEGURE SACAR; solte na faixa dourada", 3.5)


func _escolher_sacador(lado: int) -> Atleta:
	# Cada time segue a própria ordem de saque; avança só quando o time recupera o saque
	# (quem ganha o ponto sacando continua sacando).
	if lado != _lado_saque_anterior:
		_indice_saque[lado] += 1
		_lado_saque_anterior = lado
	return contexto.atleta_com_papel(lado, formacao.papel_sacador(_indice_saque[lado]))


## Entre um rally e outro, todos vão (num corte) para as posições de saque/recepção.
func _posicionar_todos() -> void:
	for a in contexto.atletas:
		var p: Vector3
		if a == contexto.sacador:
			p = Vector3(formacao.x_saque * a.lado, 0, a.lado * (quadra.meio_comprimento() + 1.0))
		else:
			var lista: Array[Vector3] = formacao.saque_proprio if a.lado == placar.sacador else formacao.recepcao
			p = formacao.posicao(lista, contexto.papel(a), a.lado)
		a.teleportar(p)
		a.yaw = 0.0 if a.lado > 0 else 180.0
		a.encerrar_acao()
	if jogador:
		jogador.definir_direcao(0.0, -6.0)


func _mao_do_sacador() -> Vector3:
	var s := contexto.sacador
	return s.posicao_fisica() + s.frente() * 0.3 + Vector3(0, s.config.altura * 0.62, 0)


func _physics_process(dt: float) -> void:
	tempo += dt
	contexto.tempo = tempo
	contexto.humano_armado = jogador != null and (acao_armada_jogador != Atleta.Acao.NENHUMA \
		or jogador.acao != Atleta.Acao.NENHUMA)
	if _pausa > 0.0:
		_pausa -= dt
		if _pausa <= 0.0:
			_entrar_fase(_proxima_fase)
	for a in cerebros:
		cerebros[a].atualizar(dt)
	for a in contexto.atletas:
		a.passo(dt)
	if arbitro.rally_ativo and contexto.fase == ContextoJogo.Fase.BOLA_EM_JOGO:
		for a in contexto.atletas:
			a.desgastar(dt)  # quanto mais longo o rally, mais cansados
	if contexto.fase == ContextoJogo.Fase.SAQUE and not bola.ativa:
		bola.segurar(_mao_do_sacador())
	bola.avancar(dt)
	_sons_do_passo()
	_assistir_posicao(dt)
	_pedido_automatico()
	_disparar_armado(dt)
	_conduzir_saque_jogador(dt)
	_verificar_contatos()
	_verificar_rede_e_invasao()
	if arbitro.rally_ativo:
		arbitro.processar_bola(bola.fisica, tempo)
		arbitro.atualizar(tempo)


## Corpo encostando na rede (entre as antenas) ou pé inteiro do outro lado da linha central.
func _verificar_rede_e_invasao() -> void:
	if not arbitro.rally_ativo or contexto.fase != ContextoJogo.Fase.BOLA_EM_JOGO:
		return
	var meia_rede := quadra.meia_largura()
	for a in contexto.atletas:
		var p := a.posicao_fisica()
		var profundidade := p.z * float(a.lado)  # > 0 = do próprio lado
		if absf(p.x) < meia_rede and absf(p.z) < regras.raio_corpo_rede_m:
			arbitro.registrar_toque_rede(a.lado)
			return
		if a.no_chao() and profundidade < -regras.meio_pe_m:
			if arbitro.registrar_invasao(a.lado, -profundidade - regras.meio_pe_m):
				return


func _entrar_fase(f: ContextoJogo.Fase) -> void:
	match f:
		ContextoJogo.Fase.SAQUE:
			contexto.fase = ContextoJogo.Fase.SAQUE
			arbitro.iniciar_rally(placar.sacador, tempo)
			_tocar(SomJogo.APITO_CURTO, POS_ARBITRO, 0.8)
			if cerebros.has(contexto.sacador):
				cerebros[contexto.sacador].notificar_saque_autorizado()
		ContextoJogo.Fase.PREPARANDO_SAQUE:
			if not placar.terminada:
				_preparar_saque()


# ---------------- Saque do jogador ----------------

## Botão SACAR: primeiro lança a bola, depois bate (no ar = viagem; no chão = flutuante).
## Saque do jogador com os valores padrão (meio da faixa dourada, na mira). Usado pelo teclado/testes.
func jogador_sacar() -> void:
	var z := Contato.zona_ideal(tipo_saque_jogador)
	jogador_soltar_saque(jogador.ponto_mirado(quadra), (z.x + z.y) * 0.5)


func saque_lancado() -> bool:
	return _jogador_lancou


## Soltou o botão SACAR: lança a bola do jeito do tipo escolhido; a batida sai sozinha
## quando a bola desce na altura de contato (na viagem o atleta também salta sozinho).
func jogador_soltar_saque(alvo: Vector3, forca: float) -> void:
	if contexto.fase != ContextoJogo.Fase.SAQUE or contexto.sacador != jogador or _jogador_lancou:
		return
	_alvo_saque = alvo
	_forca_saque = forca
	_t_saque = 0.0
	_t_carga_saque = contato.inicio_carga_salto(tipo_saque_jogador, jogador)
	_t_salto_saque = contato.atraso_salto(tipo_saque_jogador, jogador)
	jogador.direcao_desejada = Vector3.ZERO
	jogador.iniciar_acao(Atleta.Acao.SAQUE_LANCAR)
	contato.iniciar_saque_humano(jogador, bola.fisica, tipo_saque_jogador)
	bola.relancada()
	_jogador_lancou = true
	_saque_humano_ativo = true


## A cada passo durante o saque do jogador: salto da viagem e batida automática.
func _conduzir_saque_jogador(dt: float) -> void:
	if not _saque_humano_ativo:
		return
	if contexto.fase != ContextoJogo.Fase.SAQUE:
		_saque_humano_ativo = false
		return
	_t_saque += dt
	if _t_salto_saque >= 0.0:
		jogador.segurando_salto = _t_saque >= _t_carga_saque and _t_saque < _t_salto_saque
	var f := bola.fisica
	if f.velocidade.y < 0.0 and f.posicao.y <= Contato.altura_contato(tipo_saque_jogador, jogador):
		_saque_humano_ativo = false
		jogador.segurando_salto = false
		jogador.iniciar_acao(Atleta.Acao.SAQUE_BATER)
		contato.bater_saque_humano(jogador, f, tipo_saque_jogador, _alvo_saque, _forca_saque, _res)
		_aplicar_contato(jogador)


## Refaz o levantamento do jogador com a altura escolhida, mantendo onde ele ia cair
## (o erro do toque continua valendo).
func _ajustar_altura_levantamento() -> void:
	var f := bola.fisica
	var destino: Vector3 = f.prever_queda()["ponto"]
	var ap := maxf(apice_levantamento(f.posicao, destino), f.posicao.y + jogador.controles.folga_apice)
	_res.velocidade = FisicaBola.resolver_por_altura(config_bola, quadra, f.posicao, destino, ap)
	f.lancar(f.posicao, _res.velocidade, _res.giro, 0)


## Ápice do levantamento do jogador: o escolhido (altura_levantamento) ou, no automático,
## pela distância até o alvo (perto = rápida, longe = alta).
func apice_levantamento(de: Vector3, para: Vector3) -> float:
	var ctl := jogador.controles
	var apices := ctl.apices_levantamento
	if not altura_automatica:
		return apices[clampi(altura_levantamento, 0, apices.size() - 1)]
	var d := Vector2(para.x - de.x, para.z - de.z).length()
	var u := clampf((d - ctl.dist_lev_rapida_m) / maxf(ctl.dist_lev_alta_m - ctl.dist_lev_rapida_m, 0.1), 0.0, 1.0)
	var ap := lerpf(apices[0], apices[apices.size() - 1], u)
	# A bola tem que dar tempo do atacante mais perto chegar no ponto e saltar: um levantamento
	# curto para o meio, com os atacantes nas pontas, precisa subir mais.
	var t_atacante := _tempo_atacante_chegar(para)
	if t_atacante < INF:
		var g := config_bola.gravidade
		var h_ataque := ctl.altura_ataque_ref_m
		while ap < apices[apices.size() - 1] + ctl.apice_extra_max_m:
			var t_voo := sqrt(2.0 * maxf(ap - de.y, 0.0) / g) + sqrt(2.0 * maxf(ap - h_ataque, 0.0) / g)
			if t_voo >= t_atacante:
				break
			ap += 0.1
	return ap


## Tempo (s) para o companheiro mais perto (não o jogador) chegar no ponto e saltar para atacar.
func _tempo_atacante_chegar(p: Vector3) -> float:
	var melhor := INF
	for a in contexto.atletas_do_lado(jogador.lado):
		if a == jogador or contexto.papel(a) == ContextoJogo.Papel.LIBERO:
			continue
		var d := maxf(Vector2(p.x - a.posicao_fisica().x, p.z - a.posicao_fisica().z).length() \
			- jogador.controles.alcance_passada_m, 0.0)
		var v := a.config.vel_max_frente
		var d_acel := v * v / (2.0 * a.config.aceleracao)
		var t := sqrt(2.0 * d / a.config.aceleracao) if d < d_acel else v / a.config.aceleracao + (d - d_acel) / v
		melhor = minf(melhor, t + jogador.controles.tempo_salto_ataque_s)
	return melhor


## Bola de segunda / toque para o outro lado: trajetória baixa, logo acima da rede.
func _baixar_bola_de_segunda() -> void:
	var f := bola.fisica
	var destino: Vector3 = f.prever_queda()["ponto"]
	var ap := maxf(quadra.altura_rede + jogador.controles.folga_bola_de_segunda,
		f.posicao.y + jogador.controles.folga_apice * 0.5)
	_res.velocidade = FisicaBola.resolver_por_altura(config_bola, quadra, f.posicao, destino, ap)
	f.lancar(f.posicao, _res.velocidade, _res.giro, 0)


## Simulação sem tela (ferramentas): o texto do ponto vai pela mensagem, como antes.
func autojogo_sem_interface() -> bool:
	return ponto_marcado.get_connections().is_empty()


## Arma a ação do jogador: a batida sai sozinha quando a bola chega no melhor ponto da mão.
## Cortada só no ar (vale até aterrissar); manchete e toque valem por uma janela curta.
func armar_jogador(acao: Atleta.Acao) -> void:
	if acao == Atleta.Acao.ATAQUE and jogador.no_chao():
		return
	# 2º toque no mesmo botão com a ação já armada: faz agora (manual), sem esperar.
	if acao == acao_armada_jogador and acao != Atleta.Acao.ATAQUE and jogador.acao == Atleta.Acao.NENHUMA:
		acao_armada_jogador = Atleta.Acao.NENHUMA
		jogador.iniciar_acao(acao_para_bola(acao))
		return
	_dist_min_armada = INF
	# Quem aperta toque/manchete assume a bola ("minha!"): os bots do time saem da frente.
	if (acao == Atleta.Acao.MANCHETE or acao == Atleta.Acao.TOQUE) and contexto.fase == ContextoJogo.Fase.BOLA_EM_JOGO:
		contexto.chamada = jogador
	acao_armada_jogador = acao
	_q_armada = -1.0
	_janela_armada = jogador.controles.janela_armada_s


## O jogador pede o levantamento ("BOLA!"): o levantador do time prioriza ele. Só faz sentido
## para atacante, com a bola do nosso lado antes do levantamento. Devolve true se valeu.
func pedir_bola_jogador() -> bool:
	if not pode_pedir_bola():
		return false
	if contexto.pedido_bola != jogador:
		contexto.pedir_bola(jogador)
		if vozes != null:
			vozes.falar(&"bola" if vozes.rng.randf() < 0.6 else &"aqui", jogador, true)
		elif som != null:
			som.tocar(SomJogo.CHAMADA_MINHA_M, jogador.posicao_fisica() + Vector3(0, jogador.config.altura, 0), 0.8)
	else:
		contexto.t_pedido = contexto.tempo
	return true


## Dá para pedir a bola agora? Atacante (ponta), rally rolando e o nosso time ainda não
## levantou (quem deu o 1º toque também pode atacar).
func pode_pedir_bola() -> bool:
	var papel := contexto.papel(jogador)
	if papel != ContextoJogo.Papel.PONTA_ESQUERDA and papel != ContextoJogo.Papel.PONTA_DIREITA:
		return false
	if contexto.fase != ContextoJogo.Fase.BOLA_EM_JOGO or jogador.controlado_por_bot:
		return false
	var u := contexto.ultimo_toque
	var nosso := u != null and u.lado == jogador.lado and contexto.tipo_ultimo_toque != Atleta.Acao.BLOQUEIO
	if nosso:
		return contexto.toques_lado <= 1
	# Bola vindo do adversário para o nosso lado: já dá para avisar que quer a bola.
	return ContextoJogo.lado_do_ponto(contexto.previsao_ponto) == jogador.lado


## Atacante correndo para a rede depois do 1º toque do time = pedindo a bola (sem botão).
func _pedido_automatico() -> void:
	var c := jogador.controles
	if c == null or not c.pedido_bola_automatico or contexto.pedido_bola == jogador:
		return
	var u := contexto.ultimo_toque
	if u == null or u.lado != jogador.lado or contexto.toques_lado != 1 or not pode_pedir_bola():
		return
	var p := jogador.posicao_fisica()
	if absf(p.z) < c.dist_rede_pedido_m:
		return
	var v_rede := -jogador.velocidade.z * signf(p.z)  # velocidade na direção da rede
	if v_rede >= c.vel_pedido_bola or (jogador.segurando_salto and jogador.no_chao()):
		pedir_bola_jogador()


## Batida manual da cortada (2º toque no ATAQUE no ar): o braço desce agora, sem esperar.
## Se a bola não estiver ao alcance durante a batida, é ar.
func bater_agora_jogador() -> void:
	if jogador.estado != Atleta.Estado.AR or jogador.acao != Atleta.Acao.NENHUMA:
		return
	acao_armada_jogador = Atleta.Acao.NENHUMA
	jogador.iniciar_acao(Atleta.Acao.ATAQUE)


## Quando e onde a bola desce até `altura` (simulação rápida, sem efeitos). {} se não desce.
func prever_chegada(altura: float) -> Dictionary:
	if _sim_ima == null:
		_sim_ima = FisicaBola.new(config_bola, quadra)
	_sim_ima.copiar_de(bola.fisica)
	var t := 0.0
	while t < PREVISAO_IMA_MAX_S:
		_sim_ima.passo(PREVISAO_IMA_PASSO_S)
		t += PREVISAO_IMA_PASSO_S
		if _sim_ima.velocidade.y < 0.0 and _sim_ima.posicao.y <= altura:
			return {"ponto": _sim_ima.posicao, "tempo": t}
	return {}


## RECEBER com a bola na altura da cabeça: se a manchete não alcança (a bola passaria por cima
## e cairia atrás), recebe de toque, como na vida real.
func acao_para_bola(acao: Atleta.Acao) -> Atleta.Acao:
	if acao != Atleta.Acao.MANCHETE or not bola.ativa or not jogador.no_chao():
		return acao
	if contato.qualidade(jogador, Atleta.Acao.TOQUE, bola.fisica.posicao) < 0.0:
		return acao
	if bola.fisica.posicao.y < jogador.config.altura * jogador.controles.fracao_altura_toque_recepcao:
		return acao
	return acao if manchete_alcanca() else Atleta.Acao.TOQUE


## A bola ainda passa pela zona da manchete do jogador (parado onde está)?
func manchete_alcanca() -> bool:
	if _sim_ima == null:
		_sim_ima = FisicaBola.new(config_bola, quadra)
	_sim_ima.copiar_de(bola.fisica)
	var alvo := jogador.ponto_contato(Atleta.Acao.MANCHETE)
	var r := jogador.raio_contato(Atleta.Acao.MANCHETE)
	var t := 0.0
	while t < jogador.controles.previsao_toque_recepcao_s:
		if _sim_ima.posicao.distance_to(alvo) <= r:
			return true
		_sim_ima.passo(PREVISAO_IMA_PASSO_S)
		t += PREVISAO_IMA_PASSO_S
	return false


## Ímã de posição: com toque/manchete armados e a bola vindo, o corpo é puxado (devagar, só
## perto) para onde a mão precisa estar. Em 1ª pessoa é difícil acertar o ponto de contato
## no olho; o jogador ainda decide para onde ir, quando bater e a mira.
func _assistir_posicao(dt: float) -> void:
	var a := acao_armada_jogador
	if (a != Atleta.Acao.MANCHETE and a != Atleta.Acao.TOQUE) or not bola.ativa \
			or not jogador.no_chao() or jogador.controlado_por_bot or jogador.acao != Atleta.Acao.NENHUMA:
		_chegada_ima = {}
		return
	_t_ima -= dt
	if _t_ima <= 0.0:
		_t_ima = INTERVALO_IMA_S
		_chegada_ima = prever_chegada(jogador.ponto_contato(a).y)
	if _chegada_ima.is_empty() or ContextoJogo.lado_do_ponto(_chegada_ima["ponto"]) != jogador.lado:
		return
	var p: Vector3 = _chegada_ima["ponto"]
	var pj := jogador.posicao_fisica()
	var mao := jogador.ponto_contato(a) - pj  # vetor do corpo até a mão
	var falta := Vector3(p.x - mao.x - pj.x, 0.0, p.z - mao.z - pj.z)
	var c := jogador.controles
	if falta.length() > c.ima_raio_m or falta.length() < 0.02:
		return
	jogador.empurrar(falta.limit_length(c.ima_velocidade * dt))


func _disparar_armado(dt: float) -> void:
	if acao_armada_jogador == Atleta.Acao.NENHUMA:
		return
	_janela_armada -= dt
	var no_ar := acao_armada_jogador == Atleta.Acao.ATAQUE
	if no_ar and jogador.estado != Atleta.Estado.AR:
		acao_armada_jogador = Atleta.Acao.NENHUMA
		return
	if bola.ativa:
		var d := bola.fisica.posicao.distance_to(jogador.ponto_contato(acao_armada_jogador))
		_dist_min_armada = minf(_dist_min_armada, d)
	if not no_ar and _janela_armada <= 0.0:
		acao_armada_jogador = Atleta.Acao.NENHUMA
		if contexto.fase == ContextoJogo.Fase.BOLA_EM_JOGO:
			if _dist_min_armada < DIST_AVISO_LONGE_M:
				mensagem.emit("Longe! Chegue mais perto da bola", AVISO_CEDO_S)
			else:
				mensagem.emit("Cedo! Aperte quando a bola estiver chegando", AVISO_CEDO_S)
		return
	if not bola.ativa or jogador.acao != Atleta.Acao.NENHUMA:
		return
	acao_armada_jogador = acao_para_bola(acao_armada_jogador)
	var q := contato.qualidade(jogador, acao_armada_jogador, bola.fisica.posicao)
	# Qualidade prevista no próximo passo: se vai cair (ou a bola vai sair do alcance),
	# agora é o melhor ponto. Sem isso uma bola rápida atravessava o alcance sem batida.
	var q_prox := contato.qualidade(jogador, acao_armada_jogador,
		bola.fisica.posicao + bola.fisica.velocidade * dt)
	# Bate no melhor ponto, se já está ótima ou se a janela está acabando com a bola ao alcance.
	var acabando := not no_ar and _janela_armada <= dt * 2.0
	if q >= 0.0 and (q >= jogador.controles.qualidade_disparo_imediato or q_prox < q or q < _q_armada or acabando):
		jogador.iniciar_acao(acao_armada_jogador)
		acao_armada_jogador = Atleta.Acao.NENHUMA
	_q_armada = q


## Chamado pelos bots via sinal: quando um bot começa o lançamento do saque.
func _ao_bot_iniciar_acao(acao: Atleta.Acao, a: Atleta) -> void:
	if acao == Atleta.Acao.SAQUE_LANCAR and a == contexto.sacador and contexto.fase == ContextoJogo.Fase.SAQUE:
		contato.lancar_saque(a, bola.fisica, cerebros[a].saque_em_salto)
		bola.relancada()


func conectar_sinais_bots() -> void:
	for a in cerebros:
		a.acao_iniciada.connect(_ao_bot_iniciar_acao.bind(a))


# ---------------- Contatos ----------------

func _verificar_contatos() -> void:
	if not bola.ativa or contexto.fase == ContextoJogo.Fase.PONTO:
		return
	for a in contexto.atletas:
		if a.acao == Atleta.Acao.NENHUMA or a.acao == Atleta.Acao.SAQUE_LANCAR:
			continue
		var alvo: Vector3 = cerebros[a].alvo_contato() if cerebros.has(a) else alvo_jogador(a.acao)
		contato.opcoes_ataque = _opcoes_ataque_de(a)
		if a == jogador:
			_jogador_passou = toque_passa_bola()
		if contato.tentar(a, bola.fisica, alvo, _res):
			_aplicar_contato(a)
			return  # um contato por passo
	_verificar_contatos_passivos()


## Área de contato do corpo: a bola que bate nas mãos levantadas (bloqueio na rede) ou no tronco
## de quem está no caminho conta como toque, mesmo sem apertar o botão. Só para o time que recebe.
func _verificar_contatos_passivos() -> void:
	var u := contexto.ultimo_toque
	var saque := contexto.tipo_ultimo_toque == Atleta.Acao.SAQUE_BATER
	for a in contexto.atletas:
		if (u != null and u.lado == a.lado) or a.estado == Atleta.Estado.PEIXINHO or a.estado == Atleta.Estado.CAIDO:
			continue
		if saque and not a.no_chao():
			continue  # bloquear o saque é falta: as mãos levantadas não contam
		if contato.tentar_passivo(a, bola.fisica, _res):
			_aplicar_contato(a)
			return


func _aplicar_contato(a: Atleta) -> void:
	bola.fisica.lancar(bola.fisica.posicao, _res.velocidade, _res.giro, _res.semente, _res.fator_flutuacao)
	bola.relancada()
	var tipo := _tipo_arbitro(a, _res.acao)
	if tipo == Arbitro.Tipo.SAQUE:
		contexto.fase = ContextoJogo.Fase.BOLA_EM_JOGO
	arbitro.registrar_toque(a.id_jogador, a.lado, tipo, tempo, _res.duracao)
	estatisticas.registrar_toque(a.id_jogador, tipo)
	# Mesma contagem do SimuladorRally (referência dos bots): bloqueio não conta.
	var u := contexto.ultimo_toque
	var acao_anterior := contexto.tipo_ultimo_toque
	if _res.e_bloqueio:
		contexto.toques_lado = 0
	elif u != null and u.lado == a.lado and contexto.tipo_ultimo_toque != Atleta.Acao.BLOQUEIO:
		contexto.toques_lado += 1
	else:
		contexto.toques_lado = 1
	contexto.lado_posse = a.lado
	contexto.ultimo_toque = a
	contexto.tipo_ultimo_toque = _res.acao
	if _res.acao == Atleta.Acao.ATAQUE:
		_ultimo_atacante = a
		contexto.registrar_ataque(a)
	contexto.qualidade_ultimo_toque = _res.qualidade
	if a.lado != jogador.lado:
		escolha_levantamento = -1  # a bola foi para o outro lado: a escolha antiga não vale mais
	# O pedido de bola vale até o levantamento do time (ou até a bola mudar de lado).
	var pedido := contexto.pedido_bola
	if pedido != null and (a.lado != pedido.lado or contexto.toques_lado >= 2):
		contexto.pedido_bola = null
	if a == jogador:
		if contexto.chamada == jogador:
			contexto.chamada = null
		if _res.acao == Atleta.Acao.TOQUE and not jogador.controlado_por_bot:
			if _jogador_passou:
				_baixar_bola_de_segunda()
			else:
				_ajustar_altura_levantamento()
		escolha_levantamento = -1
	var q: Dictionary = bola.fisica.prever_queda()
	contexto.previsao_ponto = q["ponto"]
	contexto.previsao_tempo = q["tempo"]
	_registrar_recepcao(a, tipo, acao_anterior)
	registro.ao_contato(a, _res, tipo, u, acao_anterior, bola.fisica)
	for c in cerebros.values():
		c.notificar_contato(a, _res.acao, _res.qualidade)
	_som_contato(a, tipo)
	_avisar_levantamento_para_jogador(a)
	contato_feito.emit(a, _res.acao, _res.qualidade)
	_emitir_jogada_especial(a)
	if a == jogador:
		mensagem.emit(_texto_qualidade(_res.qualidade), 1.2)


func _reagir(corpo: CorpoAtleta, ganhou: bool) -> void:
	if not is_instance_valid(corpo) or contexto.fase != ContextoJogo.Fase.PONTO:
		return
	if ganhou:
		corpo.comemorar(PAUSA_PONTO)
	else:
		corpo.lamentar(PAUSA_PONTO)


## Um bot do time levantou para o jogador: avisa (a bola é dele, hora de atacar).
func _avisar_levantamento_para_jogador(a: Atleta) -> void:
	if a == jogador or a.lado != jogador.lado or jogador.controlado_por_bot or not cerebros.has(a):
		return
	if contexto.toques_lado == 2 and cerebros[a].papel_levantado() == contexto.papel(jogador):
		mensagem.emit("SUA BOLA! Ataque!", 1.4)


## Escolhas de ataque de quem vai bater: o jogador (botões pequenos) ou o cérebro do bot.
func _opcoes_ataque_de(a: Atleta) -> OpcoesAtaque:
	var op: OpcoesAtaque = null
	if a == jogador and not jogador.controlado_por_bot:
		if golpe_automatico:
			op = golpe_pela_mira(jogador.ponto_mirado(quadra))
		else:
			op = OpcoesAtaque.com(OpcoesAtaque.FORCAS[forca_ataque_jogador], finta_jogador, efeito_jogador, golpe_jogador)
	elif cerebros.has(a):
		op = cerebros[a].opcoes_ataque
	if op != null and op.golpe == OpcoesAtaque.Golpe.EXPLORAR and a.acao == Atleta.Acao.ATAQUE:
		op.passagem = passagem_explorar(a)
	return op


## Golpe escolhido pela mira (sem botões): curta logo depois da rede = finta; ângulo fechado e
## curta = corte; passando pela mão de fora de um bloqueador no ar = explorar; senão cortada forte.
func golpe_pela_mira(alvo: Vector3) -> OpcoesAtaque:
	var ctl := jogador.controles
	var forte: float = OpcoesAtaque.FORCAS[OpcoesAtaque.FORCAS.size() - 1]
	var prof := absf(alvo.z)  # distância do alvo até a rede (do outro lado)
	if prof < ctl.dist_finta_auto_m:
		return OpcoesAtaque.com(forte, true, OpcoesAtaque.Efeito.RETO, OpcoesAtaque.Golpe.CORTADA)
	var p := jogador.posicao_fisica()
	var lateral := absf(alvo.x - p.x)
	if prof < ctl.dist_corte_auto_m and lateral > (prof + absf(p.z)) * ctl.fator_angulo_corte:
		return OpcoesAtaque.com(forte, false, OpcoesAtaque.Efeito.RETO, OpcoesAtaque.Golpe.CORTE)
	var mao := passagem_explorar(jogador)
	if mao != Vector3.INF:
		# Distância da mão de fora até a linha bola→alvo (no plano do chão).
		var b := bola.fisica.posicao
		var ab := Vector2(alvo.x - b.x, alvo.z - b.z)
		var am := Vector2(mao.x - b.x, mao.z - b.z)
		var t := clampf(am.dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		if (am - ab * t).length() < ctl.dist_mao_explorar_m:
			return OpcoesAtaque.com(forte, false, OpcoesAtaque.Efeito.RETO, OpcoesAtaque.Golpe.EXPLORAR)
	return OpcoesAtaque.com(forte, false, OpcoesAtaque.Efeito.RETO, OpcoesAtaque.Golpe.CORTADA)


## EXPLORAR: ponto da mão de fora do bloqueador mais perto da bola (no ar, na rede). A "mão de
## fora" é a do lado da lateral mais próxima; bloqueador no meio usa o lado do ataque. INF = ninguém no ar.
func passagem_explorar(atacante: Atleta) -> Vector3:
	var p := bola.fisica.posicao
	var melhor: Atleta = null
	var melhor_d := INF
	for b in contexto.atletas:
		if b.lado == atacante.lado or b.no_chao() or absf(b.posicao_fisica().z) > contato_cfg.dist_rede_bloqueio_passivo:
			continue
		var d := absf(b.posicao_fisica().x - p.x)
		if d < melhor_d and d < DIST_MAX_BLOQUEIO_EXPLORAR_M:
			melhor_d = d
			melhor = b
	if melhor == null:
		return Vector3.INF
	var centro := melhor.ponto_contato(Atleta.Acao.BLOQUEIO)
	var fora := signf(centro.x) if absf(centro.x) > 0.8 else signf(p.x - centro.x)
	if fora == 0.0:
		fora = 1.0
	return Vector3(centro.x + fora * contato_cfg.meia_largura_maos * FRACAO_MAO_EXPLORAR, centro.y - 0.05, centro.z)


## Avisa o que acabou de acontecer para sons, efeitos e animações (ver `jogada_especial`).
func _emitir_jogada_especial(a: Atleta) -> void:
	var p := bola.fisica.posicao
	match _res.acao:
		Atleta.Acao.ATAQUE:
			_bloqueio_no_ataque = false
			for b in contexto.atletas:
				if b.lado != a.lado and not b.no_chao() and absf(b.posicao_fisica().z) < 1.6:
					_bloqueio_no_ataque = true
			if _res.finta:
				jogada_especial.emit(&"finta", a, p)
			elif _res.golpe == OpcoesAtaque.Golpe.CORTE:
				jogada_especial.emit(&"corte", a, p)
			elif _res.golpe == OpcoesAtaque.Golpe.MEIA:
				jogada_especial.emit(&"meia", a, p)
			elif bola.fisica.velocidade.length() >= VEL_CORTADA_FORTE_MS:
				jogada_especial.emit(&"cortada_forte", a, p)
		Atleta.Acao.BLOQUEIO when _res.explorada:
			jogada_especial.emit(&"bloqueio_explorado", a, p)
		Atleta.Acao.MANCHETE when _res.passivo:
			jogada_especial.emit(&"bola_no_corpo", a, p)
		Atleta.Acao.BLOQUEIO:
			jogada_especial.emit(&"bloqueio_ponto" if _res.qualidade >= contato_cfg.qualidade_bloqueio_ponto
				else &"bloqueio_toque", a, p)
		Atleta.Acao.TOQUE:
			var passou := ContextoJogo.lado_do_ponto(contexto.previsao_ponto) != a.lado
			jogada_especial.emit(&"segunda" if passou else &"levantamento", a, p)
		Atleta.Acao.MANCHETE, Atleta.Acao.PEIXINHO:
			jogada_especial.emit(&"recepcao", a, p)
		Atleta.Acao.SAQUE_BATER:
			jogada_especial.emit(&"saque", a, p)


func _tipo_arbitro(a: Atleta, acao: Atleta.Acao) -> int:
	match acao:
		Atleta.Acao.SAQUE_BATER:
			return Arbitro.Tipo.SAQUE if contexto.fase == ContextoJogo.Fase.SAQUE else Arbitro.Tipo.ATAQUE
		Atleta.Acao.MANCHETE: return Arbitro.Tipo.MANCHETE
		Atleta.Acao.TOQUE: return Arbitro.Tipo.TOQUE
		Atleta.Acao.ATAQUE: return Arbitro.Tipo.ATAQUE
		Atleta.Acao.BLOQUEIO: return Arbitro.Tipo.BLOQUEIO
		Atleta.Acao.PEIXINHO: return Arbitro.Tipo.PEIXINHO
	return Arbitro.Tipo.OUTRO


## Recepção do saque: nota A/B/C pela distância até a zona do levantador.
func _registrar_recepcao(a: Atleta, tipo: int, acao_anterior: Atleta.Acao) -> void:
	if contexto.toques_lado != 1 or a.lado == contexto.lado_sacador:
		return
	if tipo != Arbitro.Tipo.MANCHETE and tipo != Arbitro.Tipo.TOQUE and tipo != Arbitro.Tipo.PEIXINHO:
		return
	if acao_anterior != Atleta.Acao.SAQUE_BATER:
		return  # só o 1º toque depois do saque é recepção (defesa no meio do rally não conta)
	var d := Vector2(contexto.previsao_ponto.x - zona_levantador(a.lado).x,
		contexto.previsao_ponto.z - zona_levantador(a.lado).z).length()
	var nota := "A" if d < 1.5 else ("B" if d < 3.0 else "C")
	estatisticas.registrar_recepcao(a.id_jogador, nota)


func _texto_qualidade(q: float) -> String:
	if q > 0.8:
		return "Perfeito!"
	if q > 0.55:
		return "Bom"
	if q > 0.3:
		return "Ok"
	return "Contato ruim"


## Zona do levantador (onde a recepção deve chegar) de um lado.
func zona_levantador(lado: int) -> Vector3:
	var z := formacao.zona_levantador
	return Vector3(z.x * lado, 0, z.z * lado)


# ---------------- Mira do jogador ----------------

## Para onde a bola do jogador vai, conforme a ação e para onde ele olha.
func alvo_jogador(acao: Atleta.Acao) -> Vector3:
	var lado := jogador.lado
	match acao:
		Atleta.Acao.MANCHETE, Atleta.Acao.PEIXINHO:
			if contexto.toques_de(lado) >= 2:
				return jogador.ponto_mirado(quadra)  # 3º toque: manda para o outro lado
			return zona_levantador(lado)
		Atleta.Acao.TOQUE:
			if contexto.toques_de(lado) == 0 and escolha_levantamento < 0:
				return zona_levantador(lado)  # recepção de toque: vai para o levantador
			return _alvo_toque_jogador()
	return jogador.ponto_mirado(quadra)


## Nomes dos alvos de levantamento (mesma ordem de opcoes_levantamento()).
const NOMES_LEVANTAMENTO := ["Ponta esquerda", "Ponta direita", "Fundo", "Meio (curta)"]
const LEV_ESQUERDA := 0
const LEV_DIREITA := 1
const LEV_FUNDO := 2
const LEV_FRENTE := 3
## Escolha especial: passar a bola de segunda (toque/largada para o outro lado).
const LEV_PASSAR := 4
## Escolhas relativas ao corpo do levantador: a ponta da frente ou a de trás (de costas).
const LEV_PARA_FRENTE := 5
const LEV_DE_COSTAS := 6
## Ângulo (graus, relativo à rede) que separa frente / lados / fundo na escolha pelo olhar.
const ANGULO_LADO := 35.0
const ANGULO_FUNDO := 150.0
const ANGULO_PASSAR := 50.0
## Posições dos alvos de levantamento (m): afastamento da lateral, distância da rede e fundo.
const LEV_RECUO_LATERAL := 0.3
const LEV_DIST_REDE := 0.8
const LEV_DIST_FUNDO := 3.2
const LEV_DIST_FRENTE := 0.9
## Olhando para o chão a mais disto (m) além da rede: o toque vira bola de segunda.
const LEV_FOLGA_REDE_PASSAR := 0.5


## Alvos de levantamento do time do jogador: [esquerda, direita, fundo, frente].
func opcoes_levantamento() -> Array[Vector3]:
	var lado := jogador.lado
	var x := (quadra.meia_largura() - LEV_RECUO_LATERAL) * lado
	return [Vector3(-x, 0, LEV_DIST_REDE * lado), Vector3(x, 0, LEV_DIST_REDE * lado),
		Vector3(0, 0, LEV_DIST_FUNDO * lado), Vector3(0, 0, LEV_DIST_FRENTE * lado)]


## Toque do jogador passa a bola para o outro lado? (3º toque, ou no ar na rede olhando para ela).
func toque_passa_bola() -> bool:
	if escolha_levantamento == LEV_PASSAR:
		return true
	if escolha_levantamento >= 0 or contexto.toques_de(jogador.lado) == 0:
		return false  # 1º toque do time (recepção) não passa de segunda
	var no_ar_na_rede := not jogador.no_chao() and absf(jogador.posicao_fisica().z) < 1.5
	if contexto.toques_de(jogador.lado) >= 2 or (no_ar_na_rede and absf(_angulo_olhar_rede()) < ANGULO_PASSAR):
		return true
	# Olhando para o chão do outro lado: passa de segunda para lá.
	var olhado := jogador.ponto_olhado_chao()
	return olhado != Vector3.INF and olhado.z * jogador.lado < -LEV_FOLGA_REDE_PASSAR \
		and absf(olhado.z) < quadra.meio_comprimento() + jogador.controles.margem_alvo_livre_m


## Qual levantamento o olhar escolhe agora (índice de opcoes_levantamento()).
func indice_levantamento() -> int:
	if escolha_levantamento == LEV_PARA_FRENTE or escolha_levantamento == LEV_DE_COSTAS:
		# Virado para a esquerda (ou de frente para a rede, o padrão): a frente é a ponta esquerda.
		var virado_esquerda := _angulo_olhar_rede() >= 0.0
		var frente := LEV_ESQUERDA if virado_esquerda else LEV_DIREITA
		var costas := LEV_DIREITA if virado_esquerda else LEV_ESQUERDA
		return frente if escolha_levantamento == LEV_PARA_FRENTE else costas
	if escolha_levantamento >= 0 and escolha_levantamento < LEV_PASSAR:
		return escolha_levantamento
	var rel := _angulo_olhar_rede()
	if rel > ANGULO_LADO and rel < ANGULO_FUNDO:
		return LEV_ESQUERDA
	if rel < -ANGULO_LADO and rel > -ANGULO_FUNDO:
		return LEV_DIREITA
	if absf(rel) >= ANGULO_FUNDO:
		return LEV_DIREITA  # olhando para trás: levanta de costas para a ponta direita
	return LEV_FRENTE


func _angulo_olhar_rede() -> float:
	var frente_rede := 0.0 if jogador.lado > 0 else 180.0
	return wrapf(jogador.yaw - frente_rede, -180.0, 180.0)


## Levantamento escolhido pelo olhar (ou passa a bola, se for o caso).
func _alvo_toque_jogador() -> Vector3:
	if toque_passa_bola():
		return jogador.ponto_mirado(quadra)
	if escolha_levantamento >= 0:
		return opcoes_levantamento()[indice_levantamento()]
	return alvo_levantamento_livre()


## Levantamento livre: para onde o jogador olha. Olhando para o chão da própria quadra, o
## ponto olhado; olhando para cima (seguindo a bola), a direção do olhar escolhe o ponto na
## faixa de ataque junto da rede (mais de lado = mais longe), ou no fundo olhando para trás.
func alvo_levantamento_livre() -> Vector3:
	var lado := float(jogador.lado)
	var lim_x := quadra.meia_largura() - LEV_RECUO_LATERAL
	var olhado := jogador.ponto_olhado_chao()
	if olhado != Vector3.INF and olhado.z * lado > 0.0 \
			and olhado.z * lado < quadra.meio_comprimento() + jogador.controles.margem_alvo_livre_m:
		return Vector3(clampf(olhado.x, -lim_x, lim_x), 0.0,
			clampf(olhado.z * lado, LEV_DIST_FRENTE, quadra.meio_comprimento() - 0.5) * lado)
	var p := jogador.posicao_fisica()
	var rel := _angulo_olhar_rede()
	var yaw := deg_to_rad(jogador.yaw)
	var dir := Vector2(-sin(yaw), -cos(yaw))  # direção do olhar no chão (x, z)
	if absf(rel) >= ANGULO_FUNDO:
		# De costas para a rede: bola de fundo (pipe) na direção do olhar.
		var t_f := (LEV_DIST_FUNDO * lado - p.z) / dir.y if absf(dir.y) > 0.05 else 0.0
		return Vector3(clampf(p.x + dir.x * maxf(t_f, 0.0), -lim_x, lim_x), 0.0, LEV_DIST_FUNDO * lado)
	# Raio do olhar até a faixa de ataque (LEV_DIST_REDE da rede); sem cruzar, vai até a lateral.
	var z_faixa := LEV_DIST_REDE * lado
	var x := p.x
	var dz := z_faixa - p.z
	if dir.y * dz > 0.001:
		x = p.x + dir.x * (dz / dir.y)
	else:
		x = signf(dir.x) * lim_x if absf(dir.x) > 0.05 else p.x
	return Vector3(clampf(x, -lim_x, lim_x), 0.0, z_faixa)


# ---------------- Pontos ----------------

func _ao_ponto(vencedor: int, motivo: int, descricao: String) -> void:
	contexto.fase = ContextoJogo.Fase.PONTO
	registro.ao_ponto(vencedor, motivo, bola.fisica)
	_tocar(SomJogo.APITO_CURTO, POS_ARBITRO, 1.0)
	if som != null:
		som.tocar_2d(SomJogo.PONTO if vencedor == LADO_JOGADOR else SomJogo.PONTO_PERDIDO)
	# Aproveitamento do último atacante: ponto do time dele ou erro (bola dele que não voltou).
	if _ultimo_atacante != null:
		if vencedor == _ultimo_atacante.lado:
			contexto.registrar_resultado_ataque(_ultimo_atacante, true)
		elif contexto.ultimo_toque == _ultimo_atacante or arbitro.ultimo_tipo == Arbitro.Tipo.BLOQUEIO:
			contexto.registrar_resultado_ataque(_ultimo_atacante, false)
		_ultimo_atacante = null
	for at in contexto.atletas:
		at.recuperar(perfis.recuperacao_ponto)  # respira entre um rally e outro
	placar.registrar_ponto(vencedor)
	placar_mudou.emit(placar.texto_placar())
	ponto_marcado.emit(vencedor, motivo, descricao, arbitro.ultimo_tipo, arbitro.ultimo_lado,
		bola.fisica.ponto_chao)
	# Ataque que passou por um bloqueio e deu ponto para quem atacou: "bloqueio quebrado".
	if arbitro.ultimo_tipo == Arbitro.Tipo.ATAQUE and _bloqueio_no_ataque and vencedor == arbitro.ultimo_lado \
			and contexto.ultimo_toque != null:
		jogada_especial.emit(&"bloqueio_quebrado", contexto.ultimo_toque, bola.fisica.ponto_chao)
	# Reações dos bonecos: quem ganhou comemora, quem perdeu lamenta.
	# Cada um reage com um atrasinho diferente (ninguém reage no mesmo quadro que o outro).
	for at in corpos:
		if is_instance_valid(at) and is_instance_valid(corpos[at]):
			var atraso := randf() * ATRASO_MAX_REACAO_S
			get_tree().create_timer(atraso, false).timeout.connect(_reagir.bind(corpos[at], at.lado == vencedor))
	# Depois do rally: dica de leitura do atacante (quando a bola atacada veio para o jogador).
	if registro.feedback_leitura != "":
		mensagem.emit(registro.feedback_leitura, PAUSA_PONTO * 1.5)
		registro.feedback_leitura = ""
	elif autojogo_sem_interface():
		mensagem.emit(descricao, PAUSA_PONTO)
	_pausa = PAUSA_PONTO
	if _pausa_extra_set:
		_pausa = PAUSA_FIM_SET
		_pausa_extra_set = false
	_proxima_fase = ContextoJogo.Fase.PREPARANDO_SAQUE


## Fim de set (partida de 3 ou 5): descanso maior, aviso e troca do primeiro saque.
func _ao_fim_set(vencedor: int, sets: Vector2i) -> void:
	if placar.terminada:
		return
	for at in contexto.atletas:
		at.recuperar(perfis.recuperacao_set)
	var nosso := sets.x if LADO_JOGADOR == Arbitro.LADO_A else sets.y
	var deles := sets.y if LADO_JOGADOR == Arbitro.LADO_A else sets.x
	var quem := "Seu time" if vencedor == LADO_JOGADOR else "O adversário"
	mensagem.emit("Fim do set! %s venceu · sets %d x %d" % [quem, nosso, deles], PAUSA_FIM_SET)
	set_acabou.emit(vencedor, nosso, deles)
	_pausa_extra_set = true


func _ao_fim_partida(vencedor: int) -> void:
	_pausa = 0.0
	_tocar(SomJogo.APITO_LONGO, POS_ARBITRO, 1.0)
	var r := estatisticas.resumo()
	r["vencedor"] = vencedor
	r["placar"] = placar.texto_placar()
	r["id_jogador"] = jogador.id_jogador
	partida_acabou.emit(r)


# ---------------- Sons ----------------

func _tocar(evento: StringName, pos: Vector3, intensidade: float) -> void:
	if som != null:
		som.tocar(evento, pos, intensidade)


## Liga os sons que dependem de sinais dos atletas (queda do salto e do peixinho).
func _conectar_sons_atletas() -> void:
	for a in contexto.atletas:
		_passos_acumulados[a] = 0.0
		a.aterrissou.connect(_ao_aterrissar.bind(a))


func _ao_aterrissar(a: Atleta) -> void:
	if a.estado == Atleta.Estado.PEIXINHO or a.estado == Atleta.Estado.CAIDO:
		_tocar(SomJogo.PEIXINHO_QUEDA, a.posicao_fisica(), 0.9)
	else:
		_tocar(SomJogo.PASSOS, a.posicao_fisica(), INTENSIDADE_PASSO_MAX + 0.2)


func _som_contato(a: Atleta, tipo: int) -> void:
	var i := SomJogo.intensidade_por_velocidade(_res.velocidade.length())
	var p := bola.fisica.posicao
	var evento := SomJogo.MANCHETE
	match _res.acao:
		Atleta.Acao.TOQUE:
			evento = SomJogo.TOQUE
		Atleta.Acao.ATAQUE:
			evento = SomJogo.ATAQUE
		Atleta.Acao.BLOQUEIO:
			evento = SomJogo.BLOQUEIO
		Atleta.Acao.SAQUE_BATER:
			var por_baixo := a.no_chao() and p.y < a.config.altura
			evento = SomJogo.SAQUE_POR_BAIXO if por_baixo else SomJogo.SAQUE_FLUTUANTE
	if tipo == Arbitro.Tipo.SAQUE and _res.acao != Atleta.Acao.SAQUE_BATER:
		evento = SomJogo.SAQUE_FLUTUANTE
	if _res.tipo_saque >= 0:
		evento = SomJogo.SAQUE_POR_BAIXO if _res.tipo_saque == TipoSaque.Tipo.POR_BAIXO else SomJogo.SAQUE_FLUTUANTE
	_tocar(evento, p, i)


## Sons a cada passo de física: bola (chão, rede, antena), passos dos atletas e "MINHA!".
func _sons_do_passo() -> void:
	if som == null:
		return
	var f := bola.fisica
	if bola.ativa and f.eventos != 0:
		if f.eventos & FisicaBola.Evento.TOCOU_CHAO:
			var forca := clampf(absf(f.velocidade.y) / VEL_QUIQUE_FORTE, 0.15, 1.0)
			som.tocar(SomJogo.QUIQUE_CONCRETO, f.ponto_chao, forca)
		if f.eventos & FisicaBola.Evento.TOCOU_REDE:
			som.tocar(SomJogo.BOLA_REDE, f.posicao, SomJogo.intensidade_por_velocidade(f.velocidade.length()))
		if f.eventos & (FisicaBola.Evento.TOCOU_ANTENA | FisicaBola.Evento.TOCOU_POSTE):
			som.tocar(SomJogo.ANTENA, f.posicao, 0.8)
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	for a in contexto.atletas:
		if not a.no_chao():
			continue
		var v := Vector2(a.velocidade.x, a.velocidade.z).length()
		var andado: float = _passos_acumulados.get(a, 0.0) + v * dt
		if andado >= METROS_POR_PASSO:
			andado = 0.0
			var i := lerpf(INTENSIDADE_PASSO_MIN, INTENSIDADE_PASSO_MAX, clampf(v / a.config.vel_max_frente, 0.0, 1.0))
			som.tocar(SomJogo.PASSOS, a.posicao_fisica(), i)
		_passos_acumulados[a] = andado
	var chamada: Atleta = contexto.chamada
	if vozes != null:
		vozes.atualizar()  # "MINHA!", "FORA!" e as outras falas dos jogadores
	elif chamada != null and chamada != _chamada_anterior:
		som.tocar(SomJogo.CHAMADA_MINHA_M, chamada.posicao_fisica() + Vector3(0, chamada.config.altura, 0), 1.0)
	_chamada_anterior = chamada


# ---------------- Visual ----------------

func _process(dt: float) -> void:
	for a in corpos:
		var c: CorpoAtleta = corpos[a]
		c.cansaco = a.cansaco
		c.rotation.y = deg_to_rad(a.yaw)
		a.pose.olhar_para = bola.fisica.posicao if a.pose.olhar_para == Vector3.ZERO else a.pose.olhar_para
		c.aplicar_pose(a.pose, dt)
