## Cérebro de um bot do 4x4 (companheiro ou adversário, qualquer papel, qualquer lado).
## Só mexe nas ENTRADAS do Atleta (direção, giro, botão de salto, ações), como um jogador
## humano faria: nada de teleporte. Lê a bola depois do tempo de reação (com erro que diminui
## enquanto a bola voa), decide quem vai nela ("minha!") e executa recepção, levantamento,
## ataque com passada e salto carregado, bloqueio, defesa, cobertura e saque.
##
## Uso pelo jogo (a cada passo físico, ANTES do passo do atleta):
##   cerebro.atualizar(dt)
##   ... atleta.passo(dt); fisica.passo(dt)
##   se atleta.acao != NENHUMA: contato.tentar(atleta, fisica, cerebro.alvo_contato(), res)
##   depois de qualquer contato: cerebro.notificar_contato(quem, acao, qualidade) em todos os cérebros
##   quando este bot for sacar: cerebro.notificar_saque_autorizado(); quando a ação SAQUE_LANCAR
##   começar, o jogo chama contato.lancar_saque(atleta, fisica, cerebro.saque_em_salto).
class_name CerebroBot
extends RefCounted

enum Plano { FORMACAO, POSICIONAR, RECEBER, LEVANTAR, ATACAR, BLOQUEAR, SACAR, PARADO }
enum FaseSalto { ESPERA, PASSADA, CARGA, AR, FIM }
enum EstadoSaque { NADA, LANCAR, ESPERAR_BOLA, BATER }

const G := 9.81
## Passos guardados do corpo do atacante adversário (120 Hz → ~0,6 s).
const TAM_HISTORICO := 72
## Passo de simulação de referência (o jogo e o simulador rodam a 120 Hz).
const PASSO_REF := 1.0 / 120.0
## Meta do atleta que o SimuladorRally controla como "humano de mentira" (testes/estatística).
const META_HUMANO_SIMULADO := &"humano_simulado"
## Papéis que recebem levantamento (para a distribuição do jogo).
const PAPEIS_ATACANTES := [ContextoJogo.Papel.PONTA_ESQUERDA, ContextoJogo.Papel.PONTA_DIREITA, ContextoJogo.Papel.LIBERO]

var atleta: Atleta
var contexto: ContextoJogo
var cfg: ConfigBot
var formacao: Formacao4x4
## Verdadeiro quando este bot chamou a bola ("minha!"): o jogo usa para o som/balão.
var chamou := false
## O próximo saque deste bot é em salto (viagem)? O jogo passa isso para lancar_saque.
var saque_em_salto := false
var leitura := LeituraBola.new()
var rng := RandomNumberGenerator.new()
## Sorteios das jogadas criativas (separado do 'rng' para não mexer na sequência do jogo básico).
var rng_criativo := RandomNumberGenerator.new()
## Último ataque deste bot: intenção (TaticaBot.TipoAtaque) e se o corpo mostrou a direção
## real (true) ou fintou (false). Lidos pelas estatísticas/feedback depois de uma defesa.
var ultima_intencao_ataque: int = TaticaBot.TipoAtaque.DIAGONAL
var sinal_honesto := true
## Escolhas do próximo ataque deste bot (força, finta, efeito); null = padrão. O Modo4x4 entrega
## ao Contato antes de cada ataque.
var opcoes_ataque: OpcoesAtaque = null
## O último levantamento deste bot foi de costas (para o corpo arquear).
var levantamento_de_costas := false

## Contagem das jogadas criativas deste bot (estatística para testes e simulador).
var contadores := {}

var _relogio := 0.0
var _replanejar_em := -1.0
var _reavaliar_em := 0.0
var _plano: Plano = Plano.FORMACAO
var _alvo_pos := Vector3.ZERO
var _toque_do_time := 0
var _dono: Atleta
## Este levantamento será feito no ar (usa a passada/salto do ataque).
var _levanta_pulando := false
var _pref := Vector3.ZERO
var _i_ref := -1
var _t_disponivel := 0.0

# Toque planejado
var _acao: Atleta.Acao = Atleta.Acao.NENHUMA
var _alvo_bola := Vector3.ZERO
var _i_contato := -1
var _yaw_plano := 0.0
var _peixinho := false
var _folga_interceptacao := 0.0  # sobra de tempo (s) da última interceptação achada
## Altura (m) da mão no mergulho (Atleta.ponto_contato do PEIXINHO): onde o toque acontece.
const ALTURA_MAO_PEIXINHO := 0.3
var _levantar_para := -1
var _ultimo_levantado := -1
var _jogada_pendente := &""  # nome da jogada do último levantamento (diagnóstico)
var _erro_vetor := Vector3.ZERO
var _t_erro_total := 1.0
var _t_erro_fim := 0.0

# Salto (ataque, saque viagem)
var _fase_salto: FaseSalto = FaseSalto.ESPERA
var _carga_plano := 0.8
var _yaw_salto := 0.0
var _v_desejada := 0.0
var _dir_aprox := Vector3.FORWARD
var _bateu := false
var _pulou := false
var _tipo_ataque: TaticaBot.TipoAtaque = TaticaBot.TipoAtaque.DIAGONAL
var _alvo_isca := Vector3.ZERO

# Jogadas criativas
var _apice_set := -1.0          # ápice (m) do levantamento planejado (-1 = padrão)
var _segunda := false           # bola de segunda: levanta/passa para o outro lado
var _alvo_segunda := Vector3.ZERO
var _vazio_ultimo := 0.0         # tamanho (m) do último buraco achado no campo adversário
var _largada_no_ar := false      # levantando no ar: larga/ataca para o outro lado em vez de levantar
var _pipe_set := false          # levantamento para a bola de fundo
var _combinacao_ativa := false  # o outro ponta vai de isca
var _isca_papel := -1
var _ponto_isca := Vector3.INF   # ponto (local) onde a isca finge atacar (INF = o ponto dela)
var _ponto_jogada := Vector3.INF # ponto (local) da jogada combinada (INF = ponto de ataque do papel)
var _nome_jogada := &"ponta"
var _decisao_tardia_feita := false
var _pipe := false              # este atacante bate a bola de fundo (decola atrás da linha de 3 m)
var _isca := false              # este bot salta como isca (sem bater)
var _desloc_isca := Vector3.ZERO
var _morde_isca := false
var _mordeu := false
var _ataque_decidido := false
var _finta_planejada := false
var _espaco_alvo := 0.0         # nota (m) do alvo do ataque: distância ao defensor mais próximo
var _nota_ultimo_alvo := 0.0

# Bloqueio
var _bloqueio_pos := Vector3.ZERO
var _t_ataque_adv := 0.0
var _atacante_adv: Atleta
var _t_salto_adv := -1.0
var _erro_tempo := 0.0

# Cobertura e leitura da defesa
var _cobrindo := false
var _defendendo := false
var _base_defesa := Vector3.ZERO
var _pa_adv := Vector3.ZERO
var _hist_yaw := PackedFloat32Array()
var _hist_ativo := PackedByteArray()
var _hist_i := 0
var _t_ultimo_contato := 0.0
var _bloqueio_em_dupla := false
var _q_lido := Vector3.ZERO

# Saque
var _saque: EstadoSaque = EstadoSaque.NADA
var _saque_decidido := false
var _t_lancou := 0.0


func _init(a: Atleta, ctx: ContextoJogo, config: ConfigBot, form: Formacao4x4, semente := 0) -> void:
	atleta = a
	contexto = ctx
	cfg = config
	formacao = form
	if semente == 0:
		rng.randomize()
		rng_criativo.randomize()
	else:
		rng.seed = semente
		rng_criativo.seed = semente * 7919 + 13
	if cfg.limitar_ao_proprio_lado and ctx.quadra != null:
		_limitar_ao_lado()
	# Histórico curto do corpo do atacante adversário (lido com atraso = tempo de reação).
	_hist_yaw.resize(TAM_HISTORICO)
	_hist_ativo.resize(TAM_HISTORICO)


func _limitar_ao_lado() -> void:
	var q := contexto.quadra
	var lx := q.meia_largura() + q.zona_livre_lateral
	var fundo := q.meio_comprimento() + q.zona_livre_fundo
	var z0 := 0.12 if atleta.lado > 0 else -fundo
	atleta.definir_limites(AABB(Vector3(-lx, 0, z0), Vector3(2.0 * lx, 10.0, fundo - 0.12)))


# =================================================================== API

func atualizar(dt: float) -> void:
	_relogio += dt
	atleta.pose.olhar_para = contexto.fisica.posicao
	match contexto.fase:
		ContextoJogo.Fase.PONTO:
			_parar(dt)
			return
		ContextoJogo.Fase.PREPARANDO_SAQUE:
			_reiniciar_rally()
			_executar_formacao(dt)
			return
	if _replanejar_em >= 0.0 and _relogio >= _replanejar_em and _pode_replanejar():
		_replanejar_em = -1.0
		_replanejar()
	match _plano:
		Plano.FORMACAO: _executar_formacao(dt)
		Plano.SACAR: _executar_saque(dt)
		Plano.LEVANTAR when _levanta_pulando: _executar_salto(dt)
		Plano.RECEBER, Plano.LEVANTAR: _executar_toque(dt)
		Plano.ATACAR: _executar_salto(dt)
		Plano.BLOQUEAR: _executar_bloqueio(dt)
		Plano.POSICIONAR: _executar_posicionar(dt)
		_: _parar(dt)


## Alvo que o jogo passa para Contato.tentar na ação atual deste bot.
func alvo_contato() -> Vector3:
	var a := atleta.acao
	if _plano == Plano.ATACAR and a == Atleta.Acao.ATAQUE and not _isca and not _ataque_decidido:
		_decidir_na_hora_do_ataque()
	if _plano == Plano.LEVANTAR and (a == Atleta.Acao.TOQUE or a == Atleta.Acao.MANCHETE or a == Atleta.Acao.PEIXINHO):
		return _alvo_levantamento_agora()
	if _plano == Plano.LEVANTAR and a == Atleta.Acao.ATAQUE and _largada_no_ar:
		return _alvo_segunda
	return _alvo_bola


## Papel do atacante do último levantamento deste bot (-1 = o último toque não foi levantamento).
func papel_levantado() -> int:
	return _ultimo_levantado


## Chamado pelo jogo depois de QUALQUER contato na bola (inclusive os deste bot).
func notificar_contato(quem: Atleta, _acao_contato: Atleta.Acao, _qualidade: float) -> void:
	if contexto.chamada == atleta:
		contexto.chamada = null
	chamou = false
	if quem != atleta and _jogada_pendente != &"":
		# Diagnóstico: o levantamento anterior deste bot virou ataque do time?
		var atacado := quem.lado == atleta.lado and _acao_contato == Atleta.Acao.ATAQUE
		_contar("~%s_%s" % [_jogada_pendente, "atacada" if atacado else "perdida"])
		_jogada_pendente = &""
	if quem == atleta:
		_contar_jogada(_acao_contato)
	_toque_do_time = 0  # a situação mudou: nada de reavaliar com a leitura velha
	var reacao := maxf(0.05, cfg.tempo_reacao + rng.randfn(0.0, cfg.variacao_reacao))
	_t_ultimo_contato = _relogio
	if quem == atleta:
		reacao = 0.05
	elif _acao_contato == Atleta.Acao.BLOQUEIO and (_cobrindo or quem.lado == atleta.lado):
		# Quem cobre o ataque e quem defende atrás do próprio bloqueio já esperam a bola espirrar.
		reacao *= cfg.fator_reacao_cobertura
	elif quem.lado == atleta.lado and contexto.toques_lado == 2:
		reacao *= cfg.antecipacao_ataque  # atacante já espera o levantamento do próprio time
	_replanejar_em = _relogio + reacao
	if _plano == Plano.BLOQUEAR and quem.lado != atleta.lado:
		return  # o ataque adversário é justamente o que o bloqueio espera
	if _plano in [Plano.RECEBER, Plano.LEVANTAR, Plano.ATACAR, Plano.SACAR]:
		_cancelar_toque()


## Este bot é o sacador e o árbitro autorizou: lança a bola e bate.
func notificar_saque_autorizado() -> void:
	if not _saque_decidido:
		_decidir_saque()
	_alvo_bola = Formacao4x4.espelhar(_alvo_saque_na_brecha(), atleta.lado)
	_acao = Atleta.Acao.SAQUE_BATER
	_plano = Plano.SACAR
	_saque = EstadoSaque.LANCAR


# =================================================================== Planejamento

func _pode_replanejar() -> bool:
	# No ar bloqueando ou atacando, a decisão espera o pé voltar ao chão.
	if not atleta.no_chao() and (_plano == Plano.BLOQUEAR or _plano == Plano.ATACAR):
		return false
	return atleta.estado != Atleta.Estado.PEIXINHO


func _replanejar() -> void:
	leitura.ler(contexto.fisica, _relogio)
	_toque_do_time = 0
	_i_ref = -1
	_dono = null
	_cobrindo = false
	_defendendo = false
	var k := _proximo_toque_meu()
	if k > 0 and _bola_vem_para_mim(k):
		_planejar_toque_do_time(k)
	else:
		_planejar_sem_bola()


## Qual toque do meu time vem agora (1–3); 0 = a bola não é nossa para jogar.
func _proximo_toque_meu() -> int:
	var u := contexto.ultimo_toque
	if u == null or u.lado != atleta.lado:
		return 1
	var tipo := contexto.tipo_ultimo_toque
	if tipo == Atleta.Acao.BLOQUEIO:
		return 1
	if tipo == Atleta.Acao.SAQUE_BATER or tipo == Atleta.Acao.ATAQUE:
		return 0
	var k := contexto.toques_lado + 1
	return k if k <= 3 else 0


func _bola_vem_para_mim(k: int) -> bool:
	_i_ref = leitura.indice_descendo_no_lado(_altura_contato(Atleta.Acao.MANCHETE) + 0.1, 0, atleta.lado)
	# Bola do meu time que vai morrer na rede (levantamento colado/torto): ainda dá para
	# jogar mais alto, antes de ela chegar lá.
	if _i_ref < 0 and k >= 2:
		_i_ref = leitura.indice_descendo_no_lado(_altura_contato(Atleta.Acao.TOQUE) + 0.1, 0, atleta.lado)
		if _i_ref < 0:
			_i_ref = leitura.indice_descendo_no_lado(_altura_ataque_ref(), 0, atleta.lado)
	if _i_ref < 0:
		if not (leitura.caiu and leitura.ponto_queda().z * atleta.lado > 0.0):
			return false
		_i_ref = leitura.n - 1
	_pref = leitura.pos[_i_ref]
	_t_disponivel = leitura.tempo(_i_ref) - _relogio
	_setup_erro(_t_disponivel)
	# Bola que tocou no NOSSO bloqueio: se cair fora é ponto deles, então vai nela mesmo assim.
	var tocou_nosso_bloqueio := contexto.tipo_ultimo_toque == Atleta.Acao.BLOQUEIO \
		and contexto.ultimo_toque != null and contexto.ultimo_toque.lado == atleta.lado
	if k == 1 and leitura.caiu and not tocou_nosso_bloqueio:
		var queda := leitura.ponto_queda() + _erro_vetor
		if not contexto.quadra.ponto_dentro(queda, -cfg.margem_bola_fora):
			return false  # vai cair fora: deixa
	return true


func _planejar_toque_do_time(k: int) -> void:
	_toque_do_time = k
	_dono = _escolher_dono(k)
	if _dono == atleta:
		_assumir(k)
	else:
		_apoiar(k)


func _assumir(k: int) -> void:
	contexto.chamada = atleta
	chamou = true
	_dono = atleta
	match k:
		1:
			_planejar_recepcao(_mundo(formacao.zona_levantador))
		2:
			_planejar_levantamento()
		_:
			var att := _atacante_do_levantamento()
			if att == atleta and _ataque_viavel(atleta):
				_planejar_ataque()
			else:
				_planejar_recepcao(_alvo_bola_livre())


## Quem do meu time vai na bola: a chamada vale; senão menor "custo" (tempo + papel).
## O humano só conta se estiver claramente indo na bola (chamou "MINHA!" ou corre para ela);
## senão, passado o prazo, os bots assumem (a bola nunca cai entre dois sem ninguém pegar).
func _escolher_dono(k: int) -> Atleta:
	var c := _chamada_valida()
	if c != null:
		return c
	var excluir: Atleta = contexto.ultimo_toque if k >= 2 else null
	if k == 3:
		var att := _atacante_do_levantamento()
		if att != null and att != excluir and _ataque_viavel(att):
			return att
	var melhor: Atleta = null
	var menor := INF
	for b in contexto.atletas:
		if b.lado != atleta.lado or b == excluir:
			continue
		if e_humano(b) and _humano_fora_da_jogada(b):
			continue
		var custo := _custo(b, k)
		if custo < menor:
			menor = custo
			melhor = b
	# Cada bot lê a bola num instante diferente: com custos parecidos, quem chega a tempo
	# chama a bola em vez de esperar o outro (o último a chamar fica com ela).
	if melhor != atleta and k == 1 and melhor != null and not e_humano(melhor):
		var meu := _custo(atleta, k)
		if meu < 1.5 and meu <= menor + cfg.margem_chamada:
			return atleta
	return melhor


## O humano não vai nessa bola: sem ajuda ligada ele nunca sai da jogada; com ajuda, sai se
## o prazo passou e ele nem chamou nem corre para ela, ou se não chega a tempo.
func _humano_fora_da_jogada(h: Atleta) -> bool:
	if not cfg.ajudar_humano:
		return false
	if _relogio - _t_ultimo_contato < cfg.prazo_ajuda_humano:
		return false
	if _i_ref < 0:
		return false
	if not _humano_vai_na_bola(h):
		return true
	return _tempo_chegar_de(h, _pref) > leitura.tempo(_i_ref) - _relogio + cfg.folga_humano_alcance


## O humano chamou "MINHA!" ou está correndo na direção da bola.
func _humano_vai_na_bola(h: Atleta) -> bool:
	# A bola já está chegando e ele não apertou nada: não vai pegar (o bot socorre).
	if not contexto.humano_armado and leitura.tempo(_i_ref) - _relogio < cfg.prazo_humano_armar:
		return false
	if contexto.chamada == h:
		return true
	var d := Vector3(_pref.x - h.posicao_fisica().x, 0, _pref.z - h.posicao_fisica().z)
	if d.length() < 0.6 and leitura.tempo(_i_ref) - _relogio < 0.5:
		return true  # embaixo da bola e ela já chega: é a hora de ele bater
	var v := Vector3(h.velocidade.x, 0, h.velocidade.z)
	return v.dot(d.normalized()) >= cfg.vel_humano_indo


## O atleta é o jogador humano (não controlado por bot)?
static func e_humano(b: Atleta) -> bool:
	if b.has_meta(META_HUMANO_SIMULADO):
		return true
	return b is AtletaJogador and not (b as AtletaJogador).controlado_por_bot


func _custo(b: Atleta, k: int) -> float:
	var t := _tempo_chegar_de(b, _pref)
	var custo := t
	if t > _t_disponivel:
		# Não chega correndo: quem alcança mergulhando (peixinho) ainda tem chance, o líbero mais.
		# (usa a configuração do próprio companheiro: o humor dele muda o mergulho)
		var cb: ConfigBot = contexto.configs_bot.get(b, cfg)
		var alcance_mergulho := 0.45 + b.config.alcance_extra_peixinho + b.config.vel_peixinho * cb.tempo_mergulho * 0.8
		var pos_b := b.posicao_fisica()
		var falta := maxf(Vector2(_pref.x - pos_b.x, _pref.z - pos_b.z).length() - alcance_mergulho, 0.0)
		if k == 1 and cb.usar_peixinho and _tempo_para_distancia(falta, b.config) + cb.tempo_mergulho <= _t_disponivel:
			custo += 0.6
			if contexto.papel(b) == ContextoJogo.Papel.LIBERO:
				custo -= cb.bonus_custo_peixinho
		else:
			custo += 2.0
	var xl := _pref.x * atleta.lado / contexto.quadra.meia_largura()
	match contexto.papel(b):
		ContextoJogo.Papel.LEVANTADOR:
			if k == 1:
				custo += cfg.penalidade_levantador_primeiro_toque
			elif k == 2 and t <= _t_disponivel:
				custo -= cfg.bonus_levantador_segundo_toque
		ContextoJogo.Papel.LIBERO:
			if k == 1:
				custo -= cfg.bonus_libero
			elif k == 2 and _levantador_recebeu_primeira():
				# O levantador recebeu: o líbero assume o levantamento (e, se estiver melhor
				# posicionado, um atacante também pode levantar — o custo é só de distância).
				custo -= cfg.bonus_libero_levanta
		ContextoJogo.Papel.PONTA_ESQUERDA:
			custo += cfg.penalidade_fora_da_zona * maxf(xl, 0.0)
		ContextoJogo.Papel.PONTA_DIREITA:
			custo += cfg.penalidade_fora_da_zona * maxf(-xl, 0.0)
	if not b.no_chao():
		custo += 1.0
	return custo


## O primeiro toque do time foi do levantador (então ele não pode levantar de novo)?
## Quem levanta agora: o levantador, ou o líbero quando o levantador recebeu a primeira bola.
func _e_levantador_agora() -> bool:
	var p := contexto.papel(atleta)
	return p == ContextoJogo.Papel.LEVANTADOR \
		or (p == ContextoJogo.Papel.LIBERO and _levantador_recebeu_primeira())


func _levantador_recebeu_primeira() -> bool:
	var u := contexto.ultimo_toque
	return u != null and u.lado == atleta.lado and contexto.papel(u) == ContextoJogo.Papel.LEVANTADOR


func _chamada_valida() -> Atleta:
	var c := contexto.chamada
	if c != null and c != atleta and c.lado == atleta.lado:
		# "MINHA!" do humano que não chega a tempo não vale: os bots salvam a bola.
		if cfg.ajudar_humano and e_humano(c) and _i_ref >= 0 \
				and _relogio - _t_ultimo_contato >= cfg.prazo_ajuda_humano \
				and _tempo_chegar_de(c, _pref) > leitura.tempo(_i_ref) - _relogio + 3.0 * cfg.folga_humano_alcance \
				and _tempo_chegar_de(atleta, _pref) < leitura.tempo(_i_ref) - _relogio:
			return null
		return c
	return null


## Quem não vai na bola: abre espaço e vai para a posição do momento.
func _apoiar(k: int) -> void:
	_plano = Plano.POSICIONAR
	_reavaliar_em = _relogio + cfg.tempo_reavaliar_chamada
	var papel := contexto.papel(atleta)
	match k:
		1:
			if papel == ContextoJogo.Papel.LEVANTADOR:
				_alvo_pos = _mundo(formacao.zona_levantador)
			else:
				_alvo_pos = atleta.posicao_fisica()
		2:
			_alvo_pos = formacao.posicao(formacao.transicao, papel, atleta.lado)
		_:
			if _planejar_isca(papel):
				return
			_alvo_pos = _posicao_cobertura(papel)
			_cobrindo = true


func _posicao_cobertura(papel: int) -> Vector3:
	var i := leitura.indice_descendo_no_lado(_altura_ataque_ref(), 0, atleta.lado)
	if i < 0:
		return formacao.posicao(formacao.defesa_meio, papel, atleta.lado)
	return _posicao_cobertura_do_ataque(leitura.pos[i], papel)


## Posição de cobertura em volta do ponto de ataque 'p' (mundo).
func _posicao_cobertura_do_ataque(p: Vector3, papel: int) -> Vector3:
	var pa := _local(p)
	var s := -1.0 if pa.x > 0.0 else 1.0  # offsets são para ataque pela esquerda
	var slot := 0
	if papel != ContextoJogo.Papel.LEVANTADOR:
		slot = 1
		for b in contexto.atletas_do_lado(atleta.lado):
			if b == atleta:
				break
			if b != _dono and contexto.papel(b) != ContextoJogo.Papel.LEVANTADOR:
				slot += 1
	slot = mini(slot, formacao.cobertura.size() - 1)
	var o := formacao.cobertura[slot]
	return _mundo(Vector3(pa.x + o.x * s, 0, maxf(pa.z + o.z, 0.5)))


## O último toque foi o ataque (ou 3º toque) de alguém do meu time?
func _companheiro_atacou() -> bool:
	var u := contexto.ultimo_toque
	if u == null or u.lado != atleta.lado:
		return false
	return contexto.tipo_ultimo_toque == Atleta.Acao.ATAQUE or contexto.toques_lado >= 3


func _planejar_sem_bola() -> void:
	_plano = Plano.POSICIONAR
	var papel := contexto.papel(atleta)
	var u := contexto.ultimo_toque
	var adversario_com_bola := u != null and u.lado != atleta.lado \
		and contexto.tipo_ultimo_toque != Atleta.Acao.BLOQUEIO
	if adversario_com_bola and contexto.toques_lado == 2:
		_planejar_defesa_contra_ataque()
		return
	if _companheiro_atacou():
		# Cobertura: fica baixo e pronto perto do atacante até a bola passar o bloqueio.
		_cobrindo = true
		_dono = u
		_alvo_pos = atleta.posicao_fisica() if u == atleta else _posicao_cobertura_do_ataque(u.posicao_fisica(), papel)
		return
	_alvo_pos = formacao.posicao(formacao.defesa_meio, papel, atleta.lado)
	# Time que vai de bloqueio duplo: os pontas esperam a meia quadra para chegar na rede a tempo.
	if adversario_com_bola and (papel == ContextoJogo.Papel.PONTA_ESQUERDA or papel == ContextoJogo.Papel.PONTA_DIREITA) \
			and _bloqueio_duplo():
		_alvo_pos.z = atleta.lado * minf(_alvo_pos.z * atleta.lado, cfg.profundidade_espera_bloqueio_duplo)
	if _proximo_toque_meu() == 1 and _i_ref >= 0 and leitura.caiu:
		_afastar_de(leitura.ponto_queda())


## Adversário levantou: bloqueadores vão para a rede, os outros para a defesa do lado do ataque
## (e depois se ajustam lendo o corpo do atacante, ver _ajustar_defesa_pelo_sinal).
func _planejar_defesa_contra_ataque() -> void:
	var papel := contexto.papel(atleta)
	var i := leitura.indice_descendo_no_lado(_altura_ataque_ref(), 0, -atleta.lado, 0.0)
	if i < 0:
		_alvo_pos = formacao.posicao(formacao.defesa_meio, papel, atleta.lado)
		return
	var pa := leitura.pos[i]
	var xl := pa.x * atleta.lado
	var lista := formacao.defesa_para(xl)
	_alvo_pos = formacao.posicao(lista, papel, atleta.lado)
	_atacante_adv = _adversario_mais_perto(pa)
	_t_ataque_adv = leitura.tempo(i)
	_pa_adv = pa
	_base_defesa = _alvo_pos
	_defendendo = true
	_hist_ativo.fill(0)
	if absf(pa.z) > cfg.distancia_max_bloqueio:
		return
	var parceiro := -1
	_bloqueio_em_dupla = absf(xl) > 1.2 and _bloqueio_duplo()
	if _bloqueio_em_dupla:
		parceiro = ContextoJogo.Papel.PONTA_ESQUERDA if xl < 0.0 else ContextoJogo.Papel.PONTA_DIREITA
		# Todos viram onde o ponta estava na hora do levantamento: se dali ele não chega na rede
		# a tempo, ninguém conta com ele (mesma conta em todos os cérebros, sem combinar).
		var bp := contexto.atleta_com_papel(atleta.lado, parceiro)
		var ok := bp != null
		if ok:
			var p0 := bp.posicao_fisica() - bp.velocidade * (_relogio - _t_ultimo_contato)
			var dist := Vector2(pa.x - p0.x, atleta.lado * cfg.distancia_rede_bloqueio - p0.z).length()
			ok = _tempo_para_distancia(dist, bp.config) <= _t_ataque_adv - _t_ultimo_contato - cfg.folga_bloqueio_duplo
		if not ok:
			_bloqueio_em_dupla = false
			parceiro = -1
	if papel != ContextoJogo.Papel.LEVANTADOR and papel != parceiro:
		_cobrir_largada(papel, parceiro, pa)
		return
	_defendendo = false
	var hw := contexto.quadra.meia_largura() - 0.4
	var xb := clampf(pa.x, -hw, hw)
	if parceiro >= 0:
		# Dupla colada: o ponta fecha por fora (lado da antena), o levantador por dentro.
		var fora := signf(pa.x) * cfg.separacao_bloqueio_duplo * 0.5
		xb = clampf(pa.x - signf(pa.x) * 0.1, -hw, hw)
		xb += fora if papel == parceiro else -fora
	_bloqueio_pos = Vector3(xb, 0, atleta.lado * cfg.distancia_rede_bloqueio)
	_t_salto_adv = -1.0
	# Erro de tempo: na dupla é o mesmo para os dois (saltam juntos, combinado pelo "dado" comum).
	if _bloqueio_em_dupla:
		_erro_tempo = (_aleatorio_comum(7.7) * 2.0 - 1.0) * cfg.erro_tempo_bloqueio * 1.7
	else:
		_erro_tempo = rng.randfn(0.0, cfg.erro_tempo_bloqueio)
	_fase_salto = FaseSalto.ESPERA
	_morde_isca = papel == ContextoJogo.Papel.LEVANTADOR and not _bloqueio_em_dupla \
		and rng_criativo.randf() < cfg.chance_morder_isca
	_mordeu = false
	_plano = Plano.BLOQUEAR


## Há bloqueio formado: um dos defensores (o ponta do lado oposto ao ataque, ou o líbero se o
## ataque é no meio) sobe para o meio da quadra, atrás do bloqueio, e cobre a largada/bola que
## sobra dele; os outros ficam na linha e na diagonal funda. Todos os cérebros calculam igual.
func _cobrir_largada(papel: int, parceiro: int, pa: Vector3) -> void:
	if cfg.z_cobertura_largada <= 0.0 or papel == parceiro:
		return
	var xl := pa.x * atleta.lado
	var cobridor := ContextoJogo.Papel.LIBERO
	if xl < -1.5:
		cobridor = ContextoJogo.Papel.PONTA_DIREITA
	elif xl > 1.5:
		cobridor = ContextoJogo.Papel.PONTA_ESQUERDA
	var quem := contexto.atleta_com_papel(atleta.lado, cobridor)
	if cobridor == parceiro or (quem != null and e_humano(quem)):
		cobridor = ContextoJogo.Papel.LIBERO
	if papel != cobridor:
		return
	var b := _local(_alvo_pos)
	# Um pouco para o lado do bloqueio, sem sair da zona do ponta.
	b.x = lerpf(b.x, clampf(xl * 0.5, -2.0, 2.0), cfg.fracao_cobertura_largada)
	b.z = cfg.z_cobertura_largada
	_alvo_pos = _mundo(b)
	_base_defesa = _alvo_pos


## Decisão de bloqueio duplo que todo o time calcula igual (sem combinar).
func _bloqueio_duplo() -> bool:
	match cfg.preferencia_bloqueio:
		ConfigBot.PreferenciaBloqueio.SIMPLES: return false
		ConfigBot.PreferenciaBloqueio.DUPLO: return true
	return _aleatorio_comum(0.0) < cfg.chance_bloqueio_duplo


## Número 0–1 igual para todo o time (usa a qualidade do último toque como "dado" comum).
func _aleatorio_comum(sal: float) -> float:
	return absf(fmod(sin(contexto.qualidade_ultimo_toque * 9123.7 + 1.3 + sal) * 43758.5453, 1.0))


## Defesa de reflexo: bola atacada (ou devolvida pelo bloqueio) passando na zona da manchete
## de quem está pronto, antes de dar tempo de replanejar. Quem leu bem o sinal já está na linha.
func _reflexo_de_defesa() -> bool:
	var a := atleta
	var u := contexto.ultimo_toque
	if a.acao != Atleta.Acao.NENHUMA or not a.no_chao() or u == null or u.lado == atleta.lado:
		return false
	var v := contexto.fisica.velocidade
	if v.z * atleta.lado < 0.0 or v.length() < cfg.vel_max_toque_primeiro:
		return false  # a bola vai para o outro lado ou é lenta (essa se joga com plano)
	var acao := Atleta.Acao.MANCHETE
	if not _hora_do_contato(acao, false):
		acao = Atleta.Acao.TOQUE  # bola alta: defesa de toque (mãos altas)
		if not _hora_do_contato(acao, false):
			return false
	_alvo_bola = _mundo(formacao.zona_levantador)
	a.direcao_desejada = Vector3.ZERO
	a.iniciar_acao(acao)
	return true


## Entre os defensores de fundo do meu time (fora do bloqueio), sou o mais perto de 'q'?
func _sou_o_defensor_mais_perto(q: Vector3) -> bool:
	var minha := Vector2(_base_defesa.x - q.x, _base_defesa.z - q.z).length()
	for b in contexto.atletas:
		if b == atleta or b.lado != atleta.lado or contexto.papel(b) == ContextoJogo.Papel.LEVANTADOR:
			continue
		if absf(b.posicao_fisica().z) < 2.0:
			continue  # está no bloqueio
		var p := b.posicao_fisica()
		if Vector2(p.x - q.x, p.z - q.z).length() < minha - 0.3:
			return false
	return true


## Defensor de fundo: guarda o corpo do atacante adversário a cada passo e, com atraso igual ao
## tempo de reação, lê o sinal (ângulo da passada e ombro) e se desloca para a linha do ataque.
func _ajustar_defesa_pelo_sinal() -> Vector3:
	var b := _atacante_adv
	if b == null:
		return _base_defesa
	# O corpo do atacante só "diz" algo na passada (última janela antes da batida).
	var ativo := _relogio >= _t_ataque_adv - cfg.janela_sinal_passada
	_hist_i = (_hist_i + 1) % TAM_HISTORICO
	_hist_yaw[_hist_i] = b.yaw
	_hist_ativo[_hist_i] = 1 if ativo else 0
	var atraso := clampi(int(round(cfg.tempo_reacao / PASSO_REF)), 1, TAM_HISTORICO - 1)
	var j := (_hist_i - atraso + TAM_HISTORICO) % TAM_HISTORICO
	if _hist_ativo[j] == 0:
		return _base_defesa
	# Linha do ataque lida: do ponto de ataque na direção para onde o corpo apontava, até a
	# profundidade típica de queda. Só o defensor de fundo mais perto desse ponto vai nele.
	var dir := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(_hist_yaw[j]))
	var o := Vector3(_pa_adv.x, 0, _pa_adv.z)
	var dz := absf(dir.z)
	if dz < 0.2:
		return _base_defesa
	var t := (cfg.profundidade_leitura_defesa - o.z * atleta.lado) / dz
	var q := _limitar_ao_meu_lado(o + dir * t)
	var desvio := Vector3(q.x - _base_defesa.x, 0, q.z - _base_defesa.z)
	_q_lido = q
	if desvio.length() > cfg.alcance_leitura_defesa or not _sou_o_defensor_mais_perto(q):
		return _base_defesa  # o ataque lido não é na minha zona
	return _limitar_ao_meu_lado(_base_defesa + desvio * cfg.peso_leitura_sinal)


# ---------------- Recepção / defesa / bola livre ----------------

func _planejar_recepcao(alvo: Vector3) -> void:
	_alvo_bola = alvo
	var pos := atleta.posicao_fisica()
	_yaw_plano = _yaw_para(Vector3(alvo.x - pos.x, 0, alvo.z - pos.z))
	_plano = Plano.RECEBER
	_escolher_interceptacao()


func _escolher_interceptacao() -> void:
	_peixinho = false
	var v_chegada := _vel_bola_em(_i_ref)
	if cfg.usar_toque_bola_alta and v_chegada < cfg.vel_max_toque_primeiro \
			and _tentar_interceptar(Atleta.Acao.TOQUE):
		return
	if _tentar_interceptar(Atleta.Acao.MANCHETE):
		# Quem gosta de mergulhar (líbero VOADOR) mergulha quando só chegaria "no limite".
		if cfg.usar_peixinho and _folga_interceptacao < cfg.folga_prefere_peixinho:
			var i_manchete := _i_contato
			if not _tentar_peixinho():
				_acao = Atleta.Acao.MANCHETE
				_i_contato = i_manchete
		return
	if cfg.usar_peixinho and _tentar_peixinho():
		return
	# Sem tempo: corre assim mesmo para o melhor ponto da manchete.
	_acao = Atleta.Acao.MANCHETE
	_i_contato = maxi(_i_ref, 1)


## Acha a amostra da trajetória (descendo, na altura da ação) que dá para alcançar a tempo.
func _tentar_interceptar(a: Atleta.Acao) -> bool:
	var o := _offset_contato(a, _yaw_plano)
	var tol := 0.35
	var melhor := -1
	var melhor_dif := INF
	var i := leitura.indice(_relogio) + 1
	while i < leitura.n:
		var p := leitura.pos[i]
		if leitura.descendo(i) and p.z * atleta.lado >= 0.15:
			if p.y < o.y - tol:
				break
			var dif := absf(p.y - o.y)
			if dif <= tol and dif < melhor_dif:
				var q := Vector3(p.x - o.x, 0, p.z - o.z)
				var folga := leitura.tempo(i) - _relogio - cfg.margem_chegada - _tempo_chegar_de(atleta, q)
				if folga >= 0.0:
					melhor = i
					melhor_dif = dif
					_folga_interceptacao = folga
		i += 2
	if melhor < 0:
		return false
	_acao = a
	_i_contato = melhor
	return true


func _tentar_peixinho() -> bool:
	var c := atleta.config
	var alcance := 0.45 + c.alcance_extra_peixinho + c.vel_peixinho * cfg.tempo_mergulho * 0.8
	# Entre as amostras alcançáveis, a mais perto da altura da mão no mergulho (bola baixa,
	# quase no chão): é onde o toque acontece de verdade.
	var melhor := -1
	var melhor_dif := INF
	var i := leitura.indice(_relogio) + 1
	while i < leitura.n:
		var p := leitura.pos[i]
		if leitura.descendo(i) and p.y <= cfg.altura_max_peixinho and p.z * atleta.lado >= 0.15:
			var pos := atleta.posicao_fisica()
			var falta := maxf(Vector2(p.x - pos.x, p.z - pos.z).length() - alcance, 0.0)
			var t_corrida := _tempo_para_distancia(falta, c)
			var dif := absf(p.y - ALTURA_MAO_PEIXINHO)
			if t_corrida <= leitura.tempo(i) - _relogio - cfg.tempo_mergulho and dif < melhor_dif:
				melhor = i
				melhor_dif = dif
		i += 1
	if melhor < 0:
		return false
	_acao = Atleta.Acao.PEIXINHO
	_i_contato = melhor
	_peixinho = true
	_contar("plano_peixinho")
	return true


func _alvo_bola_livre() -> Vector3:
	return _mundo(Vector3(rng.randf_range(-2.5, 2.5), 0, -rng.randf_range(5.5, 7.0)))


# ---------------- Levantamento ----------------

func _planejar_levantamento() -> void:
	_limpar_criativo()
	var q := _qualidade_efetiva()
	if _tentar_segunda(q):
		return
	_levantar_para = _escolher_levantamento(q)
	if _levantar_para < 0:
		_planejar_recepcao(_alvo_bola_livre())
		return
	_plano = Plano.LEVANTAR
	_escolher_altura(q)
	_escolher_jogada(q)
	_definir_isca(q)
	_publicar_jogada()
	_orientar_levantador()
	_peixinho = false
	# Líbero na zona de frente não levanta de toque (regra): só de manchete.
	var pode_toque := not (_libero_restrito() and _pref.z * atleta.lado < contexto.quadra.linha_ataque)
	if pode_toque and _tentar_interceptar(Atleta.Acao.TOQUE):
		_tentar_levantar_pulando()
		return
	if _tentar_interceptar(Atleta.Acao.MANCHETE):
		return
	if cfg.usar_peixinho and _tentar_peixinho():
		return
	_acao = Atleta.Acao.MANCHETE
	_i_contato = maxi(_i_ref, 1)


## Levantar no ar: com alguma chance, o levantador pula e toca a bola mais alto (bola mais
## rápida e com mais altura). Reaproveita a passada/salto do ataque (Plano.LEVANTAR + _executar_salto).
## Se não der tempo ou alcance, continua com o levantamento em pé já planejado.
func _tentar_levantar_pulando() -> bool:
	if cfg.chance_levantar_pulando <= 0.0 or _segunda or rng_criativo.randf() >= cfg.chance_levantar_pulando:
		return false
	var a := atleta
	var o := _offset_contato(Atleta.Acao.TOQUE, _yaw_plano)
	var carga := cfg.carga_salto_levante
	var imp := a.calcular_impulso(carga, 0.0)
	var i := leitura.indice_descendo_ate(o.y + imp, leitura.indice(_relogio) + 1)
	if i < 0:
		return false
	var p := leitura.pos[i]
	# Perto da rede, pulando: dá para largar de leve para o lado (cai rápido) ou atacar a segunda.
	var largar := false
	if contexto.papel(a) == ContextoJogo.Papel.LEVANTADOR and p.z * a.lado < 1.6 and cfg.chance_largada_no_ar > 0.0:
		var alvo_l := _zona_vazia(cfg.largada_z)
		var chance := cfg.chance_largada_no_ar * clampf(_vazio_ultimo / cfg.vazio_segunda_m, 0.3, cfg.fator_max_vazio_segunda)
		if rng_criativo.randf() < chance:
			largar = true
			_alvo_segunda = alvo_l
	var z_min := 0.45 if largar else 1.7
	if p.z * a.lado < z_min or p.z * a.lado > cfg.distancia_max_levante_pulando:
		return false
	var tc := leitura.tempo(i) - _relogio
	var t_carga := carga * a.config.tempo_carga_max
	var t_sobe := sqrt(2.0 * imp / G)
	var chegada := _tempo_chegar_de(a, Vector3(p.x - o.x, 0, p.z - o.z))
	if chegada + t_carga + t_sobe + cfg.folga_passada > tc:
		return false
	_i_contato = i
	_carga_plano = carga
	_fase_salto = FaseSalto.ESPERA
	_bateu = false
	_pulou = false
	_isca = false
	_desloc_isca = Vector3.ZERO
	_v_desejada = 0.0
	_yaw_salto = _yaw_plano
	_dir_aprox = Vector3(0, 0, -a.lado)
	_setup_erro(maxf(tc - cfg.antecedencia_erro_ataque, 0.3))
	_erro_vetor *= cfg.fator_erro_levantamento
	_levanta_pulando = true
	if largar:
		_largada_no_ar = true
		_segunda = true
		_levantar_para = -1
		_apice_set = -1.0
		opcoes_ataque = null
		var o_at := _offset_contato(Atleta.Acao.ATAQUE, _yaw_plano)
		var i_at := leitura.indice_descendo_ate(o_at.y + imp, leitura.indice(_relogio) + 1)
		var alta_o_bastante := i_at >= 1 and leitura.pos[i_at - 1].y > o_at.y + imp \
			and leitura.pos[i_at].z * a.lado > 0.45
		if alta_o_bastante and rng_criativo.randf() < cfg.chance_atacar_segunda:
			# Agressivo: ataca a segunda bola de cima, no buraco entre os defensores.
			_acao = Atleta.Acao.ATAQUE
			_alvo_segunda = _brecha_entre_defensores()
			opcoes_ataque = OpcoesAtaque.com(OpcoesAtaque.FORCAS[1], false, OpcoesAtaque.Efeito.RETO, OpcoesAtaque.Golpe.CORTADA)
			_contar("ataque_segunda")
		else:
			_contar("largada_no_ar")
	return true


## Ponto entre os dois defensores adversários mais afastados entre si (a "costura" da defesa).
func _brecha_entre_defensores() -> Vector3:
	var defs: Array[Vector3] = []
	for b in contexto.atletas:
		if b.lado != atleta.lado:
			defs.append(b.posicao_fisica())
	var melhor := _zona_mais_vazia()
	var melhor_d := 0.0
	var hw := contexto.quadra.meia_largura() - cfg.margem_linhas_ataque
	var fundo := contexto.quadra.meio_comprimento() - cfg.margem_linhas_ataque
	for i in defs.size():
		for j in range(i + 1, defs.size()):
			var m := (defs[i] + defs[j]) * 0.5
			var d := Vector2(defs[i].x - defs[j].x, defs[i].z - defs[j].z).length()
			var z := -m.z * atleta.lado  # profundidade no campo adversário
			if d > melhor_d and z > 1.5 and z < fundo and absf(m.x) < hw:
				melhor_d = d
				melhor = Vector3(m.x, 0, m.z)
	return melhor


## Zera as escolhas criativas do levantamento anterior.
func _limpar_criativo() -> void:
	_levanta_pulando = false
	_largada_no_ar = false
	_segunda = false
	_pipe_set = false
	_combinacao_ativa = false
	_isca_papel = -1
	_ponto_isca = Vector3.INF
	_ponto_jogada = Vector3.INF
	_nome_jogada = &"ponta"
	_apice_set = -1.0
	_decisao_tardia_feita = false
	opcoes_ataque = null


## Qualidade do passe vista pelo levantador (cai se ele está longe da zona; só o levantador distribui).
func _qualidade_efetiva() -> float:
	var q := contexto.qualidade_ultimo_toque
	var zona := _mundo(formacao.zona_levantador)
	if Vector2(_pref.x - zona.x, _pref.z - zona.z).length() > 2.5:
		q = minf(q, cfg.qualidade_passe_b - 0.01)
	if not _e_levantador_agora():
		q = 0.0  # quem não é levantador manda bola alta (C)
	return q


## Distribuição pelo passe: A = qualquer opção; B = as duas pontas; C = a ponta mais segura.
## Lê o bloqueio adversário: pontas com bloqueio fechado em cima perdem peso (cfg.fuga_bloqueio).
## A bola de fundo (pipe) entra com passe A: quem ataca é o líbero (se ataca) ou uma ponta.
func _escolher_levantamento(q: float, r: RandomNumberGenerator = null) -> int:
	var rr := r if r != null else rng
	_pipe_set = false
	var papeis := [ContextoJogo.Papel.PONTA_ESQUERDA, ContextoJogo.Papel.PONTA_DIREITA, ContextoJogo.Papel.LIBERO]
	var pesos := PackedFloat32Array([cfg.peso_levantar_ponta_esquerda, cfg.peso_levantar_ponta_direita, 0.0])
	for j in 2:
		var pa := _local(formacao.posicao(formacao.pontos_ataque, papeis[j], atleta.lado))
		var fecha := clampf(_carga_bloqueio_em(pa.x) / 2.0, 0.0, 1.0)
		pesos[j] *= 1.0 - cfg.fuga_bloqueio * 0.85 * fecha
		pesos[j] *= _fator_distribuicao(papeis[j])
	var pipe_papel := -1
	if q >= cfg.qualidade_passe_a and cfg.peso_bola_fundo > 0.0:
		pipe_papel = _atacante_de_fundo(papeis)
		if pipe_papel >= 0:
			pesos[2] = cfg.peso_bola_fundo * _fator_distribuicao(pipe_papel)
	for j in 3:
		if j < 2 and not _atacante_pronto(papeis[j]):
			pesos[j] = 0.0
	if pesos[0] + pesos[1] + pesos[2] <= 0.0:
		return -1
	# Quem pediu a bola ("BOLA!") e está pronto: com passe ruim, é para ele que vai (seguro e alto).
	var pediu := contexto.pedido_valido(atleta.lado, cfg.duracao_pedido_bola)
	if q >= cfg.qualidade_passe_b:
		var j := TaticaBot.sortear(pesos, cfg.variedade_jogadas, rr)
		if j == 2:
			_pipe_set = true
			return pipe_papel
		return papeis[j]
	# Passe C: a ponta disponível mais perto da bola (levantamento mais curto e seguro).
	for j in 2:
		if pediu != null and pesos[j] > 0.0 and contexto.atleta_com_papel(atleta.lado, papeis[j]) == pediu:
			return papeis[j]
	var melhor := -1
	var menor := INF
	for j in 2:
		if pesos[j] <= 0.0:
			continue
		var pa := formacao.posicao(formacao.pontos_ataque, papeis[j], atleta.lado)
		var d := Vector2(pa.x - _pref.x, pa.z - _pref.z).length()
		if d < menor:
			menor = d
			melhor = papeis[j]
	return melhor


## Multiplicador do peso de um atacante na distribuição: o jogador humano recebe mais (é um
## treino), quem pediu a bola recebe muito mais, e quem levantou pouco recentemente sobe
## (o levantador distribui o jogo em vez de repetir sempre o mesmo atacante).
func _fator_distribuicao(papel: int) -> float:
	var b := contexto.atleta_com_papel(atleta.lado, papel)
	if b == null or b == atleta:
		return 1.0
	var f := 1.0
	if e_humano(b):
		f *= cfg.peso_levantar_humano
		if contexto.pedido_valido(atleta.lado, cfg.duracao_pedido_bola) == b:
			f *= cfg.peso_pedido_bola
	var soma := 0.0
	for p in PAPEIS_ATACANTES:
		soma += contexto.levantamentos_recentes(atleta.lado, p)
	var media := soma / PAPEIS_ATACANTES.size()
	# Quem está acertando mais recebe mais bola (o levantador INSEGURO pesa muito isso).
	var soma_ef := 0.0
	var n_ef := 0
	for p in PAPEIS_ATACANTES:
		var o := contexto.atleta_com_papel(atleta.lado, p)
		if o != null and o != atleta:
			soma_ef += contexto.eficiencia(o)
			n_ef += 1
	if n_ef > 0:
		f *= exp(cfg.peso_eficiencia * 4.0 * (contexto.eficiencia(b) - soma_ef / n_ef))
	return f * exp(-cfg.equilibrio_distribuicao * (contexto.levantamentos_recentes(atleta.lado, papel) - media))


## Quem bate a bola de fundo: o líbero (se ataca) ou a ponta pronta mais perto do ponto de fundo.
## O jogador humano não entra (ele não tem como saber que a bola de fundo é dele).
func _atacante_de_fundo(papeis: Array) -> int:
	if cfg.libero_ataca:
		return papeis[2] if _atacante_pronto(papeis[2]) else -1
	var pf := _mundo(_ponto_fundo_local())
	var melhor := -1
	var menor := INF
	for j in 2:
		if not _atacante_pronto(papeis[j]):
			continue
		var b := contexto.atleta_com_papel(atleta.lado, papeis[j])
		if e_humano(b):
			continue
		var p := b.posicao_fisica()
		var d := Vector2(pf.x - p.x, pf.z - p.z).length()
		if d < menor:
			menor = d
			melhor = papeis[j]
	return melhor


## Ponto (local) da bola de fundo: no meio, atrás da linha de 3 m.
func _ponto_fundo_local() -> Vector3:
	var pl := formacao.pontos_ataque[ContextoJogo.Papel.LIBERO]
	return Vector3(pl.x, 0, contexto.quadra.linha_ataque + cfg.recuo_pipe)


## Quanto o bloqueio adversário "fecha" a zona de ataque em x local (0 = livre, 2 = duplo na rede).
## Quem ainda está longe da rede conta menos (bloqueio atrasado/se formando).
func _carga_bloqueio_em(x_local: float) -> float:
	var c := 0.0
	for b in contexto.atletas:
		if b.lado == atleta.lado:
			continue
		var p := b.posicao_fisica()
		var bx := p.x * atleta.lado
		var z := absf(p.z)
		if absf(bx - x_local) > 1.8 or z > 4.0:
			continue
		c += 1.0 if z < 1.6 else 0.5 * (4.0 - z) / 2.4
	return c


## Escolhe a altura do levantamento (rápida/média/alta) pelo passe e pelo bloqueio.
func _escolher_altura(q: float) -> void:
	_apice_set = -1.0
	if not _e_levantador_agora():
		return
	var pa := _local(_ponto_de_ataque_do_levantamento())
	var carga := _carga_bloqueio_em(pa.x)
	var pesos := PackedFloat32Array([0.0, 1.0, 0.0])
	if q >= cfg.qualidade_passe_a:
		var perto := _atacante_perto_do_ponto(_levantar_para, cfg.distancia_max_levantamento_rapido) and not _pipe_set
		var rapida := cfg.peso_altura_rapida * (1.0 + (2.0 - minf(carga, 2.0)) * 0.5) if perto else 0.0
		pesos = PackedFloat32Array([rapida, cfg.peso_altura_media,
			cfg.peso_altura_alta * (1.0 + minf(carga, 2.0) * 0.5)])
		if _pipe_set:
			pesos = PackedFloat32Array([0.0, 0.0, 1.0])  # bola de fundo: alta, dá tempo da corrida
	elif q >= cfg.qualidade_passe_b:
		pesos = PackedFloat32Array([0.0, cfg.peso_altura_media, cfg.peso_altura_alta])
	else:
		pesos = PackedFloat32Array([0.0, 0.0, 1.0])
	var apices := [cfg.apice_rapida, cfg.apice_media, cfg.apice_alta]
	_apice_set = apices[TaticaBot.sortear(pesos, cfg.variedade_jogadas, rng_criativo)]
	_atualizar_opcoes_levantamento()


func _atacante_perto_do_ponto(papel: int, dist: float) -> bool:
	var b := contexto.atleta_com_papel(atleta.lado, papel)
	if b == null:
		return false
	var pa := _ponto_de_ataque_do_levantamento()
	var p := b.posicao_fisica()
	return Vector2(pa.x - p.x, pa.z - p.z).length() <= dist


## Ponto de ataque (mundo) para onde vai o levantamento planejado.
func _ponto_de_ataque_do_levantamento() -> Vector3:
	if _ponto_jogada != Vector3.INF:
		return _mundo(_ponto_jogada)
	if _pipe_set:
		return _mundo(_ponto_fundo_local())
	var pa := formacao.posicao(formacao.pontos_ataque, _levantar_para, atleta.lado)
	# Levantamento para o humano: o levantador puxa a bola para a faixa onde ele está (como um
	# levantador de verdade "procura" o atacante), sem tirar da rede nem jogar fora da quadra.
	var att := contexto.atleta_com_papel(atleta.lado, _levantar_para)
	if att != null and e_humano(att) and cfg.puxar_levantamento_humano > 0.0:
		var hw := contexto.quadra.meia_largura() - cfg.margem_levantamento_humano
		pa.x = lerpf(pa.x, clampf(att.posicao_fisica().x, -hw, hw), cfg.puxar_levantamento_humano)
	return pa


## Entrega o ápice escolhido ao Contato (via OpcoesAtaque.apice, que o Modo4x4 já repassa).
func _atualizar_opcoes_levantamento() -> void:
	if _apice_set < 0.0:
		opcoes_ataque = null
		return
	opcoes_ataque = OpcoesAtaque.new()
	opcoes_ataque.apice = _apice_set


## Corpo do levantador: normalmente de frente para a antena esquerda (de costas para a direita);
## às vezes vira para o lado contrário e levanta sem olhar para onde vai (engana o bloqueio).
func _orientar_levantador() -> void:
	if not _e_levantador_agora():
		var pa := formacao.posicao(formacao.pontos_ataque, _levantar_para, atleta.lado)
		var pos := atleta.posicao_fisica()
		_yaw_plano = _yaw_para(Vector3(pa.x - pos.x, 0, pa.z - pos.z))
		levantamento_de_costas = false
		return
	var olhar := -1.0  # local: -1 = esquerda
	if rng_criativo.randf() < cfg.chance_levantar_enganando:
		olhar = 1.0
	var alvo_x := _local(_ponto_de_ataque_do_levantamento()).x
	levantamento_de_costas = alvo_x * olhar < -0.3
	_yaw_plano = _yaw_para(Vector3(olhar * atleta.lado, 0, 0))


## Combinação: o outro ponta também ataca (isca) para prender o bloqueio; o levantador decide
## depois de ver o bloqueio (ver _decisao_tardia).
func _definir_isca(q: float) -> void:
	_combinacao_ativa = false
	_isca_papel = -1
	_ponto_isca = Vector3.INF
	if cfg.chance_combinacao <= 0.0 or q < cfg.qualidade_passe_a or _segunda:
		return
	var pontas := [ContextoJogo.Papel.PONTA_ESQUERDA, ContextoJogo.Papel.PONTA_DIREITA]
	var candidatos: Array = []
	if _pipe_set:
		candidatos = pontas.filter(func(x): return x != _levantar_para)  # bola de fundo: uma ponta corre o tempo
	elif _levantar_para in pontas:
		candidatos = [pontas[1] if _levantar_para == pontas[0] else pontas[0]]
	else:
		return
	for outro in candidatos:
		var b := contexto.atleta_com_papel(atleta.lado, outro)
		if b == null or b == atleta or e_humano(b):
			continue  # o humano não tem como saber que é a isca
		var pa := _local(formacao.posicao(formacao.pontos_ataque, outro, atleta.lado))
		var ponto := Vector3.INF
		# A isca corre a bola de tempo no meio (prende o bloqueio central) em vez da ponta dela.
		if _pipe_set or (_nome_jogada != &"tempo" and rng_criativo.randf() < cfg.chance_isca_no_tempo):
			ponto = _ponto_tempo_local(signf(pa.x))
			pa = ponto
		var p := _local(b.posicao_fisica())
		if Vector2(pa.x - p.x, pa.z - p.z).length() > cfg.distancia_max_isca:
			continue
		if rng_criativo.randf() < cfg.chance_combinacao:
			_combinacao_ativa = true
			_isca_papel = outro
			_ponto_isca = ponto
			return


## Ponto (local) da bola de tempo: colado no levantador, na frente (lado s = -1, esquerda)
## ou nas costas dele (s = 1, direita).
func _ponto_tempo_local(s: float) -> Vector3:
	var hw := contexto.quadra.meia_largura() - cfg.margem_linhas_ataque
	var xl := _local(_pref).x + s * cfg.distancia_tempo_levantador
	return Vector3(clampf(xl, -hw, hw), 0, formacao.pontos_ataque[ContextoJogo.Papel.LEVANTADOR].z)


## Jogada combinada para a ponta escolhida: bola na ponta, de meia (mais para dentro) ou de
## tempo (rápida colada no levantador). A de tempo só para bot perto do ponto e com passe A.
func _escolher_jogada(q: float) -> void:
	_ponto_jogada = Vector3.INF
	_nome_jogada = &"ponta"
	if _pipe_set or _segunda or not _e_levantador_agora() or q < cfg.qualidade_passe_b:
		return
	if _levantar_para != ContextoJogo.Papel.PONTA_ESQUERDA and _levantar_para != ContextoJogo.Papel.PONTA_DIREITA:
		return
	var b := contexto.atleta_com_papel(atleta.lado, _levantar_para)
	if b == null:
		return
	var base := _local(formacao.posicao(formacao.pontos_ataque, _levantar_para, atleta.lado))
	var s := signf(base.x)
	var tempo := _ponto_tempo_local(s)
	var meia := Vector3(base.x - s * cfg.deslocamento_meia, 0, base.z)
	var bp := _local(b.posicao_fisica())
	var chutada := Vector3(s * (contexto.quadra.meia_largura() - cfg.recuo_lateral_chutada), 0, base.z)
	var pesos := PackedFloat32Array([cfg.peso_jogada_ponta, 0.0, 0.0, 0.0])
	# Meia e tempo só para quem já está perto do ponto (quem acabou de passar lá no fundo não chega).
	if Vector2(bp.x - meia.x, bp.z - meia.z).length() <= cfg.distancia_max_tempo:
		pesos[1] = cfg.peso_jogada_meia
	# Chutada: rápida na ponta, só para bot já perto da antena (o humano recebe a bola alta).
	if not e_humano(b) and Vector2(bp.x - chutada.x, bp.z - chutada.z).length() <= cfg.distancia_max_tempo:
		pesos[3] = cfg.peso_jogada_chutada
	if q >= cfg.qualidade_passe_a and not e_humano(b) \
			and Vector2(bp.x - tempo.x, bp.z - tempo.z).length() <= cfg.distancia_max_tempo:
		pesos[2] = cfg.peso_jogada_tempo
	if pesos[1] + pesos[2] + pesos[3] <= 0.0:
		return
	match TaticaBot.sortear(pesos, cfg.variedade_jogadas, rng_criativo):
		3:
			_ponto_jogada = chutada
			_nome_jogada = &"chutada"
			_apice_set = cfg.apice_chutada
		1:
			_ponto_jogada = meia
			_nome_jogada = &"meia"
			if _apice_set > 0.0:
				_apice_set = maxf(_apice_set, cfg.apice_media)  # meia: nada de bola rápida
		2:
			_ponto_jogada = tempo
			_nome_jogada = &"tempo"
			_apice_set = cfg.apice_rapida
	_atualizar_opcoes_levantamento()


## Deixa o time saber o que o levantador decidiu (o atacante da bola de fundo e a isca leem).
## Só vale enquanto este levantador for o último a tocar (2º toque do time).
func _publicar_jogada() -> void:
	contexto.set_meta(_chave_jogada(), {
		"levantador": atleta,
		"pipe": _levantar_para if _pipe_set else -1,
		"isca": _isca_papel,
		"papel_alvo": _levantar_para,
		# Ponto combinado só nas jogadas (meia/tempo); na bola normal cada um usa a própria posição.
		"ponto_alvo": _mundo(_ponto_jogada) if _ponto_jogada != Vector3.INF else Vector3.INF,
		"ponto_isca": _mundo(_ponto_isca) if _ponto_isca != Vector3.INF else Vector3.INF,
		"ultimo": contexto.ultimo_toque,
	})


## Jogada que o levantador do meu time já combinou para o levantamento que ainda vai sair
## (o time viu o sinal): vale entre o 1º toque e o levantamento. {} se não há.
func _jogada_combinada() -> Dictionary:
	var chave := _chave_jogada()
	if not contexto.has_meta(chave) or contexto.toques_lado != 1:
		return {}
	var m: Dictionary = contexto.get_meta(chave)
	if m.get("ultimo") != contexto.ultimo_toque or m["levantador"] == atleta:
		return {}
	return m


## Onde esperar o levantamento se a jogada combinada me envolve (atacante ou isca): no início
## da passada do ponto combinado. Vector3.INF se a jogada não é comigo.
func _posicao_da_jogada() -> Vector3:
	if _toque_do_time != 2 or _dono == atleta:
		return Vector3.INF
	var m := _jogada_combinada()
	if m.is_empty():
		return Vector3.INF
	var papel := contexto.papel(atleta)
	var ponto := Vector3.INF
	if m["papel_alvo"] == papel:
		ponto = m["ponto_alvo"]
	elif m["isca"] == papel:
		ponto = m["ponto_isca"]
	if ponto == Vector3.INF:
		return Vector3.INF
	var l := _local(ponto)
	return _mundo(Vector3(l.x, 0, l.z + cfg.recuo_inicio_passada))


## Nome da meta do time no contexto (metadado não aceita '-').
func _chave_jogada() -> String:
	return "jogada_a" if atleta.lado > 0 else "jogada_b"


func _jogada_do_time() -> Dictionary:
	var chave := _chave_jogada()
	if not contexto.has_meta(chave):
		return {}
	var m: Variant = contexto.get_meta(chave)
	if m["levantador"] != contexto.ultimo_toque or contexto.toques_lado != 2:
		return {}
	return m


## Bola de segunda: perto da rede, passe bom e bloqueio fraco → toca a bola para o outro lado
## na zona mais vazia da defesa (ápice baixo, de toque).
func _tentar_segunda(q: float) -> bool:
	if cfg.chance_segunda <= 0.0 or contexto.papel(atleta) == ContextoJogo.Papel.LIBERO:
		return false
	var e_levantador := contexto.papel(atleta) == ContextoJogo.Papel.LEVANTADOR
	if _pref.z * atleta.lado > cfg.distancia_max_segunda or contexto.qualidade_ultimo_toque < cfg.qualidade_minima_segunda:
		return false
	if not e_levantador and q >= 0.0 and contexto.toques_lado != 1:
		return false
	var perto := 0
	for b in contexto.atletas:
		if b.lado != atleta.lado and absf(b.posicao_fisica().z) < 2.2:
			perto += 1
	var fator := 1.5 if perto == 0 else (1.0 if perto == 1 else 0.25)
	if not e_levantador:
		fator *= 0.5
	# Levantador esperto: olha o campo do outro lado; quanto maior o buraco, mais vontade de passar.
	# Às vezes o buraco é curto (logo depois da rede): aí a segunda é uma largada rápida.
	var curta := rng_criativo.randf() < 0.5
	var alvo := _zona_vazia(cfg.largada_z) if curta else _zona_mais_vazia()
	fator *= clampf(_vazio_ultimo / cfg.vazio_segunda_m, 0.3, cfg.fator_max_vazio_segunda)
	if rng_criativo.randf() >= cfg.chance_segunda * fator:
		return false
	_alvo_segunda = alvo
	_contar("segunda_curta" if curta else "segunda_funda")
	_segunda = true
	levantamento_de_costas = false
	_levantar_para = -1
	_apice_set = cfg.apice_segunda
	_atualizar_opcoes_levantamento()
	_yaw_plano = _yaw_para(Vector3(0, 0, -atleta.lado))
	_peixinho = false
	if _tentar_interceptar(Atleta.Acao.TOQUE):
		_plano = Plano.LEVANTAR
		return true
	_segunda = false
	_apice_set = -1.0
	opcoes_ataque = null
	return false


## Ponto (mundo) do campo adversário mais longe dos defensores (entre vários sorteados).
func _zona_mais_vazia() -> Vector3:
	var q := contexto.quadra
	return _zona_vazia(Vector2(2.0, q.meio_comprimento() - cfg.margem_linhas_ataque))


## Ponto vazio do campo adversário numa faixa de profundidade (m da rede). Guarda em
## `_vazio_ultimo` a distância até o defensor mais perto (o tamanho do buraco).
func _zona_vazia(faixa_z: Vector2) -> Vector3:
	var q := contexto.quadra
	var hw := q.meia_largura() - cfg.margem_linhas_ataque
	var melhor := Vector3.ZERO
	var melhor_d := -1.0
	for _k in 12:
		var c := _mundo(Vector3(rng_criativo.randf_range(-hw, hw), 0, -rng_criativo.randf_range(faixa_z.x, faixa_z.y)))
		var dmin := INF
		for b in contexto.atletas:
			if b.lado == atleta.lado:
				continue
			var p := b.posicao_fisica()
			dmin = minf(dmin, Vector2(c.x - p.x, c.z - p.z).length())
		if dmin > melhor_d:
			melhor_d = dmin
			melhor = c
	_vazio_ultimo = melhor_d
	return melhor


## Na hora do toque, o levantador olha o bloqueio de novo e (às vezes) troca de ponta.
func _decisao_tardia() -> void:
	_decisao_tardia_feita = true
	if _segunda:
		return
	var q := _qualidade_efetiva()
	if _atender_pedido(q):
		return
	if not _e_levantador_agora() \
			or atleta.acao != Atleta.Acao.TOQUE or rng_criativo.randf() >= cfg.chance_decisao_tardia:
		return
	var antes := _levantar_para
	var antes_pipe := _pipe_set
	var novo := _escolher_levantamento(q, rng_criativo)
	if novo < 0:
		_levantar_para = antes
		_pipe_set = antes_pipe
		return
	_trocar_levantamento(novo, q)
	_contar("decisao_tardia")


## O jogador humano pediu a bola depois que o levantador decidiu: na hora do toque ele muda
## para o humano (se ele está numa ponta e pronto).
func _atender_pedido(q: float) -> bool:
	var h := contexto.pedido_valido(atleta.lado, cfg.duracao_pedido_bola)
	if h == null or h == atleta or not e_humano(h):
		return false
	var papel := contexto.papel(h)
	if papel == _levantar_para and not _pipe_set:
		return false
	if papel != ContextoJogo.Papel.PONTA_ESQUERDA and papel != ContextoJogo.Papel.PONTA_DIREITA:
		return false
	if not _atacante_pronto(papel):
		return false
	_pipe_set = false
	_trocar_levantamento(papel, q)
	_contar("atendeu_pedido")
	return true


func _trocar_levantamento(papel: int, q: float) -> void:
	_levantar_para = papel
	_ponto_jogada = Vector3.INF
	_escolher_altura(q)
	_escolher_jogada(q)
	_definir_isca(q)
	_publicar_jogada()
	_orientar_levantador()


## Decoy (combinação): este ponta também faz a aproximação e salta sem bater, no mesmo ritmo do
## atacante de verdade. Devolve true se assumiu o papel de isca.
func _planejar_isca(papel: int) -> bool:
	var m := _jogada_do_time()
	if m.is_empty() or m["isca"] != papel or papel == ContextoJogo.Papel.LEVANTADOR:
		return false
	var i := leitura.indice_descendo_no_lado(_altura_ataque_ref(), 0, atleta.lado)
	if i < 0:
		return false
	var p := leitura.pos[i]
	var ponto := formacao.posicao(formacao.pontos_ataque, papel, atleta.lado)
	if m.get("ponto_isca", Vector3.INF) != Vector3.INF:
		ponto = m["ponto_isca"]  # isca correndo a bola de tempo no meio
	var pos := atleta.posicao_fisica()
	var d := maxf(Vector2(ponto.x - pos.x, ponto.z - pos.z).length() - 1.5, 0.0)
	var tc := leitura.tempo(i) - _relogio
	if _tempo_para_distancia(d, atleta.config) + 0.4 > tc:
		return false
	_isca = true
	_desloc_isca = Vector3(ponto.x - p.x, 0, ponto.z - p.z)
	_acao = Atleta.Acao.ATAQUE
	_alvo_bola = _mundo(Vector3(0, 0, -4.0))
	_alvo_isca = _alvo_bola
	_yaw_salto = _yaw_para(Vector3(0, 0, -atleta.lado))
	_dir_aprox = Vector3(0, 0, -atleta.lado)
	_carga_plano = cfg.carga_salto_ataque
	_fase_salto = FaseSalto.ESPERA
	_bateu = false
	_pulou = false
	_v_desejada = _v_passada()
	_setup_erro(maxf(tc - cfg.antecedencia_erro_ataque, 0.3))
	_erro_vetor *= cfg.fator_erro_levantamento
	_plano = Plano.ATACAR
	_contar("isca")
	return true


func _contar(chave: String) -> void:
	contadores[chave] = int(contadores.get(chave, 0)) + 1


## Conta a jogada criativa que acabou de acontecer (chamado no contato do próprio bot).
func _contar_jogada(acao: Atleta.Acao) -> void:
	_ultimo_levantado = _levantar_para if _plano == Plano.LEVANTAR and not _segunda else -1
	_jogada_pendente = &""
	if _ultimo_levantado >= 0:
		_jogada_pendente = &"fundo" if _pipe_set else _nome_jogada
	if _plano == Plano.LEVANTAR and acao != Atleta.Acao.ATAQUE:
		if _segunda:
			_contar("segunda")
		elif _apice_set > 0.0 and acao == Atleta.Acao.TOQUE:
			if _apice_set <= cfg.apice_rapida + 0.01:
				_contar("levantamento_rapido")
			elif _apice_set >= cfg.apice_alta - 0.01:
				_contar("levantamento_alto")
			else:
				_contar("levantamento_medio")
		if _levanta_pulando and acao == Atleta.Acao.TOQUE:
			_contar("levantamento_no_ar")
		if not _segunda:
			if _ultimo_levantado >= 0:
				contexto.registrar_distribuicao(atleta.lado, _ultimo_levantado, cfg.decaimento_distribuicao)
				if _ponto_jogada != Vector3.INF:
					_contar("jogada_" + String(_nome_jogada))
				if _ponto_isca != Vector3.INF and _combinacao_ativa:
					_contar("isca_no_tempo")
			if _pipe_set:
				_contar("levantamento_fundo")
			if _combinacao_ativa:
				_contar("combinacao")
			if levantamento_de_costas:
				_contar("levantamento_de_costas")
	elif _plano == Plano.ATACAR and not _isca:
		_contar("ataque")
		if _pipe:
			_contar("ataque_fundo")
		var op := opcoes_ataque
		if op != null and acao == Atleta.Acao.ATAQUE:
			if op.finta:
				_contar("finta")
			if op.golpe != OpcoesAtaque.Golpe.CORTADA:
				_contar("golpe_" + OpcoesAtaque.NOMES_GOLPE[op.golpe].to_lower())
			if op.efeito != OpcoesAtaque.Efeito.RETO:
				_contar("efeito_" + OpcoesAtaque.NOMES_EFEITO[op.efeito].to_lower())
			if not op.finta:
				_contar("forca_" + OpcoesAtaque.NOMES_FORCA[_indice_forca(op.forca)].to_lower())
		elif acao == Atleta.Acao.TOQUE:
			_contar("largada")


static func _indice_forca(f: float) -> int:
	var melhor := 0
	for k in OpcoesAtaque.FORCAS.size():
		if absf(OpcoesAtaque.FORCAS[k] - f) < absf(OpcoesAtaque.FORCAS[melhor] - f):
			melhor = k
	return melhor


## Este bot é o líbero e segue a regra do líbero (não ataca acima da rede nem na frente)?
func _libero_restrito() -> bool:
	return contexto.papel(atleta) == ContextoJogo.Papel.LIBERO and not cfg.libero_ataca


func _atacante_pronto(papel: int) -> bool:
	var b := contexto.atleta_com_papel(atleta.lado, papel)
	if b == null or b == atleta:
		return false
	var pa := formacao.posicao(formacao.pontos_ataque, papel, atleta.lado)
	var p := b.posicao_fisica()
	# Humano longe da rede e sem se mexer não é opção de levantamento (o bot não o põe em apuros).
	var lim := cfg.distancia_max_atacante_pronto
	if e_humano(b):
		lim = cfg.distancia_max_humano_pronto
		if contexto.pedido_valido(atleta.lado, cfg.duracao_pedido_bola) == b:
			return true
	return Vector2(pa.x - p.x, pa.z - p.z).length() <= lim


## Alvo no chão do levantamento, calculado na hora do contato (a partir de onde a bola está).
func _alvo_levantamento_agora() -> Vector3:
	if _segunda:
		return _alvo_segunda
	if not _decisao_tardia_feita:
		_decisao_tardia()
	var att := contexto.atleta_com_papel(atleta.lado, _levantar_para)
	var pa := _ponto_de_ataque_do_levantamento()
	var h := 2.9
	if att != null:
		h = att.config.alcance_em_pe() - 0.12 + att.calcular_impulso(cfg.carga_salto_ataque, att.config.vel_max_frente * 0.4)
	var apice := cfg.apice_manchete * 0.9
	if atleta.acao == Atleta.Acao.TOQUE:
		apice = _apice_set if _apice_set > 0.0 else cfg.apice_levantamento
	if att != null and e_humano(att) and _ponto_jogada == Vector3.INF:
		apice += cfg.apice_extra_humano  # um pouco mais alta: dá tempo de o humano chegar
	return TaticaBot.alvo_levantamento(contexto.fisica.posicao, pa, h, apice, contexto.fisica.raio())


# ---------------- Ataque ----------------

## Atacante que o levantamento procura: o dono do ponto de ataque mais perto de onde a bola desce.
## Levantamento ruim (longe de todos os pontos) também tem dono: quem chega primeiro, para o ataque
## nunca virar bola de graça só porque o levantador (humano) mandou a bola para um lugar estranho.
func _atacante_do_levantamento() -> Atleta:
	var m := _jogada_do_time()
	if not m.is_empty() and m["pipe"] >= 0:
		var bf := contexto.atleta_com_papel(atleta.lado, m["pipe"])
		if bf != null and bf != contexto.ultimo_toque:
			return bf
	var i := leitura.indice_descendo_no_lado(_altura_ataque_ref(), 0, atleta.lado)
	if i < 0:
		return null
	var p := leitura.pos[i]
	# Jogada combinada: a bola desceu perto do ponto combinado → é de quem o levantador escolheu.
	if not m.is_empty() and m.get("papel_alvo", -1) >= 0 and m.get("ponto_alvo", Vector3.INF) != Vector3.INF:
		var pj: Vector3 = m["ponto_alvo"]
		if Vector2(pj.x - p.x, pj.z - p.z).length() <= cfg.raio_ponto_jogada:
			var bj := contexto.atleta_com_papel(atleta.lado, m["papel_alvo"])
			if bj != null and bj != contexto.ultimo_toque and not (e_humano(bj) and _humano_fora_da_jogada(bj)):
				return bj
	var melhor: Atleta = null
	var menor := cfg.distancia_max_atacante_levantamento
	for papel in [ContextoJogo.Papel.PONTA_ESQUERDA, ContextoJogo.Papel.PONTA_DIREITA, ContextoJogo.Papel.LIBERO]:
		if papel == ContextoJogo.Papel.LIBERO and (cfg.peso_bola_fundo <= 0.0 or not cfg.libero_ataca):
			continue
		var b := contexto.atleta_com_papel(atleta.lado, papel)
		if b == null or b == contexto.ultimo_toque:
			continue
		if e_humano(b) and _humano_fora_da_jogada(b):
			continue
		var pa := formacao.posicao(formacao.pontos_ataque, papel, atleta.lado)
		var d := Vector2(pa.x - p.x, pa.z - p.z).length()
		# Quem já está perto da bola (mais do que do próprio ponto) também conta.
		var bp := b.posicao_fisica()
		d = minf(d, Vector2(bp.x - p.x, bp.z - p.z).length() + 0.8)
		if d < menor:
			menor = d
			melhor = b
	return melhor


## Dá para atacar? A passada pode ser curta (o salto usa menos carga se faltar tempo).
## Para os companheiros a conta é mais folgada: só tiram a bola do atacante se for impossível.
func _ataque_viavel(b: Atleta) -> bool:
	var i := leitura.indice_descendo_no_lado(_altura_ataque_ref(), 0, atleta.lado)
	if i < 0:
		return false
	var p := leitura.pos[i]
	var folga_fundo := cfg.folga_ataque_de_fundo if not _jogada_do_time().is_empty() and _jogada_do_time()["pipe"] == contexto.papel(b) else 0.0
	if p.z * atleta.lado > contexto.quadra.linha_ataque + cfg.folga_levantamento_ruim + folga_fundo:
		return false
	var folga := 0.0 if b == atleta else 0.3
	var bp := b.posicao_fisica()
	var d := maxf(Vector2(p.x - bp.x, p.z - bp.z).length() - 1.5, 0.0)
	return _tempo_para_distancia(d, b.config) + 0.4 <= leitura.tempo(i) - _relogio + folga


func _planejar_ataque() -> void:
	var i := leitura.indice_descendo_no_lado(_altura_ataque_ref(), 0, atleta.lado)
	var p := leitura.pos[i]
	var pa := _local(p)
	var bloqueio := _bloqueio_adversario(pa)
	# Quem já está indo para a rede conta como bloqueio (ele ainda está se formando na hora de planejar).
	if bloqueio.y <= 0.0 and _carga_bloqueio_em(pa.x) > 0.4:
		bloqueio.y = 1.0
	_tipo_ataque = TaticaBot.escolher_ataque(cfg, rng, bloqueio.x, bloqueio.y > 0.0, cfg.bonus_explorar_bloqueio_coberto)
	var m := _jogada_do_time()
	_pipe = not m.is_empty() and m["pipe"] == contexto.papel(atleta)
	opcoes_ataque = null
	_ataque_decidido = false
	# Largada: toque no ar ou, com chance_finta, finta (ataque com opcoes.finta, toque macio por cima do bloqueio).
	_finta_planejada = _tipo_ataque == TaticaBot.TipoAtaque.LARGADA and not _pipe and rng_criativo.randf() < cfg.chance_finta
	_acao = Atleta.Acao.TOQUE if _tipo_ataque == TaticaBot.TipoAtaque.LARGADA and not _finta_planejada else Atleta.Acao.ATAQUE
	_alvo_bola = _mundo(_melhor_alvo_ataque(_tipo_ataque, pa))
	var isca := _mundo(TaticaBot.alvo_ataque(TaticaBot.tipo_isca(_tipo_ataque), pa, cfg, contexto.quadra, rng))
	# Sinal do corpo: honesto (aponta a direção real) ou finta (aponta a isca), sorteado pelo disfarce.
	sinal_honesto = rng.randf() >= cfg.disfarce_sinais
	ultima_intencao_ataque = _tipo_ataque
	var dir_real := Vector3(_alvo_bola.x - p.x, 0, _alvo_bola.z - p.z).normalized()
	var dir_isca := Vector3(isca.x - p.x, 0, isca.z - p.z).normalized()
	var dir_sinal := dir_real if sinal_honesto else dir_real.lerp(dir_isca, cfg.forca_finta).normalized()
	_yaw_salto = _yaw_para(dir_sinal)
	_alvo_isca = isca
	# Carga planejada cheia; se a passada atrasar, _executar_salto encurta a carga.
	var tc := leitura.tempo(i) - _relogio
	var bp := atleta.posicao_fisica()
	_carga_plano = cfg.carga_salto_ataque
	_fase_salto = FaseSalto.ESPERA
	_bateu = false
	_pulou = false
	_v_desejada = _v_passada()
	# Ângulo da passada = primeiro sinal (cedo): corre na direção do sinal, puxada para a rede.
	_dir_aprox = Vector3(0, 0, -atleta.lado).lerp(dir_sinal, cfg.angulo_passada_sinal).normalized()
	# O erro de leitura precisa sumir até a decolagem (não até a batida): no ar não dá para corrigir.
	_setup_erro(maxf(tc - cfg.antecedencia_erro_ataque, 0.3))
	_erro_vetor *= cfg.fator_erro_levantamento  # levantamento do próprio time: leitura mais fácil
	_plano = Plano.ATACAR


## Na hora da batida o bloqueio já está formado: lê de novo e escolhe força, efeito e finta
## (o corpo já mostrou a direção na passada; aqui só entram os detalhes da batida).
func _decidir_na_hora_do_ataque() -> void:
	_ataque_decidido = true
	var pa := _local(contexto.fisica.posicao)
	var bloqueio := _bloqueio_adversario(pa)
	if bloqueio.y <= 0.0 and _carga_bloqueio_em(pa.x) > 0.4:
		bloqueio.y = 1.0
	var finta := _finta_planejada
	# A defesa já se mexeu: relê as brechas. Só com o corpo fintando (sinal honesto não se trai).
	if not _pipe and not sinal_honesto:
		var antes := _nota_alvo(_local(_alvo_bola), pa)
		var novo := _melhor_alvo_ataque(_tipo_ataque, pa)
		if _nota_ultimo_alvo > antes + 0.4:
			_alvo_bola = _mundo(novo)
	var alvo_local := _local(_alvo_bola)
	_espaco_alvo = _nota_alvo(alvo_local, pa)
	opcoes_ataque = _escolher_opcoes_ataque(pa, alvo_local, bloqueio, finta)


## Força, efeito e finta do ataque: finta perto do bloqueio; efeito de lado para contornar as mãos
## do bloqueio; efeito para baixo para a bola mergulhar logo depois dele; força suave e precisa
## contra defesa adiantada. Pesos e chances vêm do ConfigBot.
func _escolher_opcoes_ataque(pa: Vector3, alvo_local: Vector3, bloqueio: Vector2, finta: bool) -> OpcoesAtaque:
	var op := OpcoesAtaque.new()
	if finta:
		op.finta = true
		op.forca = OpcoesAtaque.FORCAS[0]
		return op
	var adiantada := false
	for b in contexto.atletas:
		if b.lado == atleta.lado:
			continue
		var z := absf(b.posicao_fisica().z)
		if z > 2.4 and z < cfg.profundidade_defesa_adiantada:
			adiantada = true
	# Brecha grande (alvo longe de qualquer defensor): bate forte; defesa colada no alvo: controla.
	var livre := _espaco_alvo >= cfg.espaco_livre_bater_forte
	var f_forte := 1.0 if bloqueio.y > 0.0 else 1.4
	if livre:
		f_forte *= 1.6
	var f_suave := 2.5 if adiantada else 1.0
	if livre:
		f_suave *= 0.5
	var pesos := PackedFloat32Array([cfg.peso_forca_suave * f_suave, cfg.peso_forca_media, cfg.peso_forca_forte * f_forte])
	if pesos[0] + pesos[1] + pesos[2] <= 0.0:
		pesos[2] = 1.0
	# A força varia menos que a direção: bola fraca à toa só atrapalha o próprio time.
	op.forca = OpcoesAtaque.FORCAS[TaticaBot.sortear(pesos, cfg.variedade_jogadas * 0.5, rng_criativo)]
	var com_bloqueio := bloqueio.y > 0.0
	var direcional := _tipo_ataque == TaticaBot.TipoAtaque.DIAGONAL or _tipo_ataque == TaticaBot.TipoAtaque.PARALELA
	if _tipo_ataque == TaticaBot.TipoAtaque.EXPLORAR_BLOQUEIO:
		op.golpe = OpcoesAtaque.Golpe.EXPLORAR
		op.forca = 1.0
		return op
	if com_bloqueio and _tipo_ataque == TaticaBot.TipoAtaque.DIAGONAL and rng_criativo.randf() < cfg.chance_golpe_corte:
		op.golpe = OpcoesAtaque.Golpe.CORTE
		return op
	if com_bloqueio and not adiantada and rng_criativo.randf() < cfg.chance_golpe_meia:
		op.golpe = OpcoesAtaque.Golpe.MEIA
		return op
	if com_bloqueio and direcional and rng_criativo.randf() < cfg.chance_efeito_baixo:
		op.efeito = OpcoesAtaque.Efeito.BAIXO
	elif com_bloqueio and rng_criativo.randf() < cfg.chance_efeito_lado * (0.5 + 0.5 * bloqueio.x):
		op.efeito = OpcoesAtaque.Efeito.ESQUERDA if alvo_local.x < pa.x else OpcoesAtaque.Efeito.DIREITA
	return op


## Escolhe o alvo do ataque lendo a defesa: sorteia alguns alvos do tipo pedido e fica com o
## de maior nota (mais longe dos defensores e do bloqueio). Devolve local; a nota fica em _nota_ultimo_alvo.
func _melhor_alvo_ataque(tipo: TaticaBot.TipoAtaque, pa: Vector3) -> Vector3:
	var melhor := TaticaBot.alvo_ataque(tipo, pa, cfg, contexto.quadra, rng)
	_nota_ultimo_alvo = -INF
	for _k in maxi(cfg.amostras_alvo_ataque, 1):
		var t := TaticaBot.alvo_ataque(tipo, pa, cfg, contexto.quadra, rng)
		var n := _nota_alvo(t, pa) + rng_criativo.randf() * cfg.ruido_alvo_ataque
		if n > _nota_ultimo_alvo:
			_nota_ultimo_alvo = n
			melhor = t
	_nota_ultimo_alvo = _nota_alvo(melhor, pa)
	return melhor


## Nota (m) de um alvo local: distância ao defensor adversário mais próximo (limitada), menos o
## risco de a bola esbarrar no bloqueio que cobre a linha do ataque.
func _nota_alvo(t: Vector3, pa: Vector3) -> float:
	var cap := cfg.distancia_cobertura_defensor
	var d_def := cap
	var risco := 0.0
	# Onde a bola cruza a rede, vista do atacante (para saber quem a bloqueia).
	var x_rede := pa.x
	if pa.z - t.z > 0.1:
		x_rede = pa.x + (t.x - pa.x) * pa.z / (pa.z - t.z)
	for b in contexto.atletas:
		if b.lado == atleta.lado:
			continue
		var bl := _local(b.posicao_fisica())
		if absf(bl.z) < 1.6 and t.z < -2.6:
			# Bloqueador: só cobre alvos que passam pela mão dele.
			risco = maxf(risco, clampf(1.0 - absf(bl.x - x_rede) / 1.5, 0.0, 1.0))
			continue
		# Defensor: a bola leva tempo para chegar; ele corre em direção ao alvo.
		var d := Vector2(bl.x - t.x, bl.z - t.z).length()
		d_def = minf(d_def, d)
	return d_def - cfg.peso_bloqueio_alvo * risco * cfg.leitura_bloqueio


## (linha coberta 0–1, há bloqueio 0/1) olhando os adversários perto da rede.
func _bloqueio_adversario(pa: Vector3) -> Vector2:
	var coberta := 0.0
	var tem := 0.0
	for b in contexto.atletas:
		if b.lado == atleta.lado or absf(b.posicao_fisica().z) > 1.5:
			continue
		var bx := b.posicao_fisica().x * atleta.lado
		if absf(bx - pa.x) < 2.0:
			tem = 1.0
			if absf(pa.x) > 0.8 and signf(bx) == signf(pa.x) and absf(bx) >= absf(pa.x) - 0.6:
				coberta = 1.0
	return Vector2(coberta, tem)


## Alvo (local, lado adversário em z<0) do saque: com 'chance_saque_na_brecha' escolhe, entre vários
## candidatos, o mais longe dos recebedores adversários (entre dois deles, ou no canto vazio).
func _alvo_saque_na_brecha() -> Vector3:
	var melhor := TaticaBot.alvo_saque(cfg, contexto.quadra, rng)
	if rng_criativo.randf() >= cfg.chance_saque_na_brecha:
		return melhor
	var nota_melhor := -INF
	for _k in maxi(cfg.amostras_alvo_saque, 1):
		var t := TaticaBot.alvo_saque(cfg, contexto.quadra, rng)
		var n := _nota_saque(t) + rng_criativo.randf() * 0.5
		if n > nota_melhor:
			nota_melhor = n
			melhor = t
	return melhor


## Distância (m) do alvo do saque ao recebedor adversário mais próximo.
func _nota_saque(t: Vector3) -> float:
	var d_min := 99.0
	for b in contexto.atletas:
		if b.lado == atleta.lado:
			continue
		var bl := _local(b.posicao_fisica())
		d_min = minf(d_min, Vector2(bl.x - t.x, bl.z - t.z).length())
	return d_min


func _decidir_saque() -> void:
	saque_em_salto = rng.randf() < clampf(cfg.chance_saque_viagem + cfg.agressividade_saque * 0.3, 0.0, 1.0)
	_saque_decidido = true


# =================================================================== Execução

func _executar_formacao(dt: float) -> void:
	var papel := contexto.papel(atleta)
	var lista := formacao.recepcao if contexto.lado_sacador != atleta.lado else formacao.saque_proprio
	_alvo_pos = formacao.posicao(lista, papel, atleta.lado)
	if contexto.sacador == atleta:
		if not _saque_decidido:
			_decidir_saque()
		var recuo := cfg.recuo_saque_viagem if saque_em_salto else cfg.recuo_saque_flutuante
		_alvo_pos = _mundo(Vector3(formacao.x_saque, 0, contexto.quadra.meio_comprimento() + recuo))
	_mover_para(_alvo_pos, dt, _yaw_para(Vector3(0, 0, -atleta.lado)))


func _executar_posicionar(dt: float) -> void:
	if _toque_do_time > 0 and _relogio >= _reavaliar_em:
		_reavaliar_em = _relogio + cfg.tempo_reavaliar_chamada
		if _chamada_valida() == null and _relogio < leitura.tempo(_i_ref):
			var novo := _escolher_dono(_toque_do_time)
			if novo == atleta or _ninguem_chamou_e_eu_alcanco(novo):
				_assumir(_toque_do_time)
				return
			_dono = novo
	if _reflexo_de_defesa():
		return
	var alvo := _alvo_pos
	var na_jogada := _posicao_da_jogada()
	if na_jogada != Vector3.INF:
		alvo = _limitar_ao_meu_lado(na_jogada)
	if _defendendo:
		alvo = _ajustar_defesa_pelo_sinal()
	if _toque_do_time > 0 and _dono != atleta:
		alvo = _longe_de(alvo, _pref)
	var b := contexto.fisica.posicao
	var pos := atleta.posicao_fisica()
	_mover_para(alvo, dt, _yaw_para(Vector3(b.x - pos.x, 0, b.z - pos.z)))


## Desempate: passou o tempo de todo mundo reagir e ninguém chamou a bola (cada um achou
## que era do outro). Se eu chego a tempo, eu vou (menos na bola do humano sem ajuda).
func _ninguem_chamou_e_eu_alcanco(escolhido: Atleta) -> bool:
	if escolhido != null and e_humano(escolhido) and not _humano_fora_da_jogada(escolhido):
		return false
	var prazo := cfg.tempo_reacao + 2.0 * cfg.variacao_reacao + cfg.tempo_reavaliar_chamada
	if _relogio - _t_ultimo_contato < prazo:
		return false
	return _tempo_chegar_de(atleta, _pref) <= leitura.tempo(_i_ref) - _relogio


func _executar_toque(dt: float) -> void:
	var a := atleta
	a.segurando_salto = false
	# Outro companheiro chamou depois de mim ("minha!"): deixo com ele.
	var c := _chamada_valida()
	if c != null and a.acao == Atleta.Acao.NENHUMA and _toque_do_time > 0:
		chamou = false
		_apoiar(_toque_do_time)
		_dono = c
		return
	if not a.no_chao():
		a.direcao_desejada = Vector3.ZERO
		return
	var p := leitura.pos[_i_contato]
	var t_rest := leitura.tempo(_i_contato) - _relogio
	if t_rest < -0.4 and a.acao == Atleta.Acao.NENHUMA:
		_cancelar_toque()
		return
	if _toque_do_time == 1 and _reflexo_de_defesa():
		return
	if _peixinho:
		_executar_peixinho(p, t_rest, dt)
		return
	_t_erro_fim = minf(_t_erro_fim, leitura.tempo(_i_contato))
	var o := _offset_contato(_acao, _yaw_plano)
	var q := Vector3(p.x - o.x, 0, p.z - o.z) + _erro_atual()
	_mover_para(q, dt, _yaw_plano)
	if a.acao == Atleta.Acao.NENHUMA and _hora_do_contato(_acao, true):
		a.iniciar_acao(_acao)


func _executar_peixinho(p: Vector3, t_rest: float, dt: float) -> void:
	var c := atleta.config
	var pos := atleta.posicao_fisica()
	var d := Vector3(p.x - pos.x, 0, p.z - pos.z)
	var dist := d.length()
	var dir := d / dist if dist > 0.01 else atleta.frente()
	# A mão do mergulho já sai 'alcance0' à frente e avança com o corpo: mergulha quando o
	# deslizar até a bola levar o mesmo tempo que falta para ela chegar.
	var alcance0 := 0.45 + c.alcance_extra_peixinho  # mesmo alcance de Atleta.ponto_contato()
	var t_voo := maxf(dist - alcance0, 0.0) / c.vel_peixinho
	if atleta.acao == Atleta.Acao.NENHUMA and (t_rest <= t_voo + dt or t_rest <= 0.05):
		atleta.direcao_desejada = dir
		if atleta.iniciar_acao(Atleta.Acao.PEIXINHO):
			_contar("mergulhou")
		return
	# Antes: fica a uma distância boa para o mergulho (nem colado, nem longe demais).
	_mover_para(p - dir * (alcance0 + c.vel_peixinho * cfg.tempo_mergulho * 0.5), dt, _yaw_para(d))


## Passada + salto carregado para bater (ataque, largada ou saque viagem): o pico do salto
## coincide com a bola passando pela altura da mão.
func _executar_salto(dt: float) -> void:
	var a := atleta
	if a.estado == Atleta.Estado.AR:
		a.direcao_desejada = Vector3.ZERO
		a.segurando_salto = false
		_pulou = true
		if not _isca and not _bateu and a.acao == Atleta.Acao.NENHUMA and _hora_do_contato(_acao, false):
			a.iniciar_acao(_acao)
			_bateu = true
		_olhar_sinal()
		return
	if a.estado == Atleta.Estado.PEIXINHO or a.estado == Atleta.Estado.CAIDO:
		return
	if _pulou or _bateu:
		if _isca:
			_cancelar_toque()  # a isca já cumpriu o papel: volta a posicionar
		elif contexto.ultimo_toque != atleta:
			_desistir_do_salto()  # errou a bola: libera para o time tentar salvar
		else:
			_cancelar_toque()  # aterrissou: volta a posicionar
		return
	var c := a.config
	var carregando := a.estado == Atleta.Estado.CARREGANDO
	var t_carga := _carga_plano * c.tempo_carga_max
	var v_saida := _vel_saida_prevista(t_carga)
	var imp := a.calcular_impulso(a.carga if carregando else _carga_plano, v_saida)
	var o := _offset_contato(_acao, _yaw_salto)
	var i := leitura.indice_descendo_ate(o.y + imp, leitura.indice(_relogio))
	if i < 0:
		if carregando:
			a.segurando_salto = false
		else:
			_desistir_do_salto()
		return
	var p := leitura.pos[i] + _desloc_isca  # isca: salta no ponto dela, no ritmo da bola
	var tc := leitura.tempo(i) - _relogio
	var t_sobe := sqrt(2.0 * imp / G)
	var pos := a.posicao_fisica()
	# Deriva no ar: a velocidade da saída continua (em parte) durante a subida.
	var ate_p := Vector3(p.x - o.x - pos.x, 0, p.z - o.z - pos.z)
	if _fase_salto != FaseSalto.ESPERA and ate_p.length() > 0.8:
		_dir_aprox = ate_p.normalized()
	var v_ar := _dir_aprox * v_saida
	if carregando:
		v_ar = Vector3(a.velocidade.x, 0, a.velocidade.z)
	var deriva := v_ar * c.conserva_horizontal_salto * t_sobe
	var decolagem := _limitar_decolagem(Vector3(p.x - o.x - deriva.x, 0, p.z - o.z - deriva.z) + _erro_atual())
	var d := Vector3(decolagem.x - pos.x, 0, decolagem.z - pos.z)
	_girar(_yaw_corpo_passada(d, tc), dt)
	a.pose.olhar_para = contexto.fisica.posicao
	if carregando:
		a.direcao_desejada = d.normalized() if d.length() > 0.05 else Vector3.ZERO
		# Solta quando o salto com a carga ATUAL chega ao pico junto com a bola.
		if tc <= t_sobe + dt * 0.5:
			a.segurando_salto = false
		return
	var v_ao_longo := Vector3(a.velocidade.x, 0, a.velocidade.z).dot(d.normalized()) if d.length() > 0.01 else 0.0
	if _fase_salto == FaseSalto.ESPERA:
		# Começa a passada no último instante que ainda permite a carga planejada (com folga).
		var dist_espera := maxf(d.length() - _distancia_na_carga(_v_na_batida(d.length(), v_ao_longo), t_carga), 0.0)
		var t_press_plano := tc - t_sobe - t_carga
		if _tempo_corrida(dist_espera, v_ao_longo) + cfg.folga_passada < t_press_plano:
			_mover_para(_inicio_passada(decolagem, pos), dt, _yaw_corpo_passada(d, tc))
			return
		_fase_salto = FaseSalto.PASSADA
	# Passada: atrasado → encurta a carga (resolvida do zero a cada passo, sem "catraca").
	var v_bat := _v_na_batida(d.length(), v_ao_longo)
	t_carga = _resolver_carga(d.length(), v_bat, v_ao_longo, tc - t_sobe)
	if absf(t_carga / c.tempo_carga_max - _carga_plano) > 0.01:
		# Carga mudou: refaz a conta do tempo com a nova altura do salto.
		_carga_plano = t_carga / c.tempo_carga_max
		imp = a.calcular_impulso(_carga_plano, _vel_saida_prevista(t_carga))
		var i2 := leitura.indice_descendo_ate(o.y + imp, leitura.indice(_relogio))
		if i2 >= 0:
			tc = leitura.tempo(i2) - _relogio
		t_sobe = sqrt(2.0 * imp / G)
	var dist_press := maxf(d.length() - _distancia_na_carga(v_bat, t_carga), 0.0)
	var t_press := tc - t_sobe - t_carga
	if t_press <= dt * 0.5 or (dist_press <= 0.05 and t_press <= cfg.folga_passada):
		a.segurando_salto = true
		_fase_salto = FaseSalto.CARGA
		a.direcao_desejada = d.normalized() if d.length() > 0.05 else Vector3.ZERO
		return
	_v_desejada = clampf(dist_press / maxf(t_press, 0.05), 0.0, c.vel_max_frente)
	var vmax := _vel_max_dir(d.normalized())
	a.direcao_desejada = d.normalized() * clampf(_v_desejada / maxf(vmax, 0.1), 0.0, 1.0)


## Ponto onde a passada começa: 'comprimento_passada' atrás da decolagem, na direção da
## aproximação. No saque viagem o sacador já está no lugar.
func _inicio_passada(decolagem: Vector3, pos: Vector3) -> Vector3:
	if _acao == Atleta.Acao.SAQUE_BATER:
		return pos
	var s := decolagem - _dir_aprox * cfg.comprimento_passada
	return _limitar_ao_meu_lado(s)


## Velocidade de chegada planejada da passada (o atleta acelera até ela).
func _v_passada() -> float:
	return atleta.config.vel_max_frente * cfg.fracao_vel_passada


## Rapidez prevista ao apertar o salto (fim da corrida), dado quanto falta correr.
func _v_na_batida(dist: float, v_ao_longo: float) -> float:
	var v0 := maxf(v_ao_longo, 0.0)
	var v := sqrt(v0 * v0 + 2.0 * atleta.config.aceleracao * maxf(dist - 0.8, 0.0))
	return clampf(v, v0, maxf(_v_passada(), v0))


## Tempo de carga (s) que cabe no tempo até soltar 't_ate_soltar': corrida até o ponto de
## apertar + carga = t_ate_soltar. Bisseção (a distância andada agachado depende da carga).
func _resolver_carga(dist: float, v_bat: float, v_ao_longo: float, t_ate_soltar: float) -> float:
	var c := atleta.config
	var t_max := cfg.carga_salto_ataque * c.tempo_carga_max
	var t_min := cfg.carga_minima_ataque * c.tempo_carga_max
	if _tempo_corrida(maxf(dist - _distancia_na_carga(v_bat, t_max), 0.0), v_ao_longo) + t_max <= t_ate_soltar:
		return t_max
	var lo := t_min
	var hi := t_max
	for _k in 7:
		var m := (lo + hi) * 0.5
		if _tempo_corrida(maxf(dist - _distancia_na_carga(v_bat, m), 0.0), v_ao_longo) + m <= t_ate_soltar:
			lo = m
		else:
			hi = m
	return lo


## Tempo para correr 'dist' partindo da velocidade 'v0' (na direção do alvo; negativa = indo
## para o lado contrário, precisa frear antes).
func _tempo_corrida(dist: float, v0: float) -> float:
	var c := atleta.config
	var a := c.aceleracao
	# Corpo um pouco virado para o sinal: a corrida não chega à velocidade máxima de frente.
	var vtop := c.vel_max_frente * cfg.fator_velocidade * cfg.fracao_vel_corrida_passada
	var t := 0.0
	if v0 < 0.0:
		t = -v0 / c.frenagem
		dist += v0 * v0 / (2.0 * c.frenagem)
		v0 = 0.0
	v0 = minf(v0, vtop)
	var d_acel := (vtop * vtop - v0 * v0) / (2.0 * a)
	if dist <= d_acel:
		return t + (-v0 + sqrt(v0 * v0 + 2.0 * a * dist)) / a
	return t + (vtop - v0) / a + (dist - d_acel) / vtop


## Para onde o corpo aponta na passada: quadril e ombros já mostram o sinal (ângulo da
## passada, peso 'angulo_passada_sinal') e, nos últimos 'tempo_revelar_direcao' s, o corpo
## gira todo para o sinal (honesto = direção real; finta = isca).
func _yaw_corpo_passada(d: Vector3, tc: float) -> float:
	if _acao == Atleta.Acao.SAQUE_BATER or d.length() < 0.3:
		return _yaw_salto
	var yaw_corrida := _yaw_para(d)
	var f := clampf(1.0 - (tc - cfg.tempo_revelar_direcao) / maxf(cfg.tempo_revelar_direcao, 0.05), 0.0, 1.0)
	var w := lerpf(cfg.angulo_passada_sinal, 1.0, f)
	var lim := cfg.giro_max_corpo_passada if f <= 0.0 else 90.0
	return yaw_corrida + clampf(wrapf(_yaw_salto - yaw_corrida, -180.0, 180.0) * w, -lim, lim)


## Não deu para atacar (a bola não desce na altura do salto): libera a bola para o time
## (tira a chamada) e replaneja já — este bot ou um companheiro joga o 3º toque por baixo.
func _desistir_do_salto() -> void:
	var era_ataque := _acao == Atleta.Acao.ATAQUE or _acao == Atleta.Acao.TOQUE
	_cancelar_toque()
	if era_ataque and _plano != Plano.SACAR:
		if contexto.chamada == atleta:
			contexto.chamada = null
		chamou = false
		_replanejar_em = _relogio


func _olhar_sinal() -> void:
	# Últimos instantes: o olhar vai para o alvo real (sinal honesto) ou para a isca (finta).
	var f := contexto.fisica
	var perto := atleta.ponto_contato(_acao).distance_to(f.posicao) < f.velocidade.length() * cfg.tempo_olhar_alvo
	if perto and _acao != Atleta.Acao.SAQUE_BATER:
		atleta.pose.olhar_para = _alvo_bola if sinal_honesto else _alvo_isca


func _executar_bloqueio(dt: float) -> void:
	var a := atleta
	if a.estado == Atleta.Estado.AR:
		a.direcao_desejada = Vector3.ZERO
		if a.acao == Atleta.Acao.NENHUMA and _bola_atacada_pelo_adversario() \
				and _hora_do_contato(Atleta.Acao.BLOQUEIO, false):
			a.iniciar_acao(Atleta.Acao.BLOQUEIO)
		return
	if not a.no_chao():
		return
	if _fase_salto == FaseSalto.AR:
		_cancelar_toque()  # voltou ao chão
		return
	if _atacante_adv != null and _t_salto_adv < 0.0 and not _atacante_adv.no_chao():
		_t_salto_adv = _relogio
	if _morde_isca and not _mordeu and _t_salto_adv < 0.0:
		_tentar_morder_isca()
	var c := a.config
	var imp := a.calcular_impulso(cfg.carga_salto_bloqueio, 0.0)
	var t_sobe := sqrt(2.0 * imp / G)
	var t_carga := cfg.carga_salto_bloqueio * c.tempo_carga_max
	var t_pico := _t_ataque_adv + cfg.atraso_bloqueio + _erro_tempo
	# Longe do lugar do bloqueio: corre de frente para ele (passada cruzada); perto, de frente
	# para a rede.
	var ate := Vector3(_bloqueio_pos.x - a.posicao_fisica().x, 0, _bloqueio_pos.z - a.posicao_fisica().z)
	var longe := ate.length() > cfg.distancia_colado_bloqueio
	var yaw_blq := _yaw_para(Vector3(0, 0, -a.lado))
	if longe and a.estado != Atleta.Estado.CARREGANDO:
		yaw_blq = _yaw_para(ate)
	_mover_para(_bloqueio_pos, dt, yaw_blq)
	if a.estado == Atleta.Estado.CARREGANDO:
		# Solta quando a subida com a carga que JÁ tem leva o pico para a hora certa.
		var t_sobe_agora := sqrt(2.0 * a.calcular_impulso(a.carga, 0.0) / G)
		var solta := _relogio >= t_pico - t_sobe_agora
		if _bloqueio_em_dupla:
			# A dupla sai do chão junta: os dois contam a partir do salto do atacante (que ambos
			# veem no mesmo instante); a conta pelo tempo previsto só vale se ele não saltar.
			solta = _relogio >= t_pico - t_sobe + 0.1
		if _t_salto_adv >= 0.0:
			solta = solta or _relogio >= _t_salto_adv + cfg.atraso_bloqueio + _erro_tempo
		if solta:
			a.segurando_salto = false
			_fase_salto = FaseSalto.AR
	else:
		# Atrasado (ainda correndo para o lugar): carrega menos e salta mais baixo, mas na hora.
		var t_sobe_min := sqrt(2.0 * a.calcular_impulso(0.0, 0.0) / G)
		var inicio := t_pico - t_sobe - t_carga - 0.1
		if longe:
			# Na dupla, o atrasado sai junto com o parceiro (na conta de 't_sobe').
			inicio = t_pico - (t_sobe + 0.15 if _bloqueio_em_dupla else t_sobe_min + 0.05)
		if _relogio >= inicio:
			if ate.length() > cfg.distancia_max_salto_bloqueio:
				# Não chegou na rede: saltar longe dela não bloqueia nada. Vai defender.
				_cancelar_toque()
				_alvo_pos = _base_defesa
				_defendendo = true
				return
			a.segurando_salto = true
	if _relogio > _t_ataque_adv + 1.5:
		_cancelar_toque()


## Combinação adversária: outro atacante (que não é o da bola) corre/salta na rede e o bloqueador
## solo "morde a isca", deslizando para ele e deixando o atacante de verdade livre.
func _tentar_morder_isca() -> void:
	for b in contexto.atletas:
		if b.lado == atleta.lado or b == _atacante_adv or contexto.papel(b) == ContextoJogo.Papel.LEVANTADOR:
			continue
		var p := b.posicao_fisica()
		var vh := Vector2(b.velocidade.x, b.velocidade.z).length()
		if absf(p.z) < 3.0 and (not b.no_chao() or vh > 2.5):
			_mordeu = true
			var hw := contexto.quadra.meia_largura() - 0.4
			_bloqueio_pos.x = clampf(p.x, -hw, hw)
			_contar("mordeu_isca")
			return


func _bola_atacada_pelo_adversario() -> bool:
	var u := contexto.ultimo_toque
	if u == null or u.lado == atleta.lado:
		return false
	return contexto.tipo_ultimo_toque == Atleta.Acao.ATAQUE or contexto.toques_lado >= 3


func _executar_saque(dt: float) -> void:
	var a := atleta
	var frente_rede := _yaw_para(Vector3(0, 0, -a.lado))
	match _saque:
		EstadoSaque.LANCAR:
			_girar(frente_rede, dt)
			a.direcao_desejada = Vector3.ZERO
			if a.no_chao() and a.velocidade.length() < 0.3:
				a.iniciar_acao(Atleta.Acao.SAQUE_LANCAR)
				_saque = EstadoSaque.ESPERAR_BOLA
				_t_lancou = _relogio
		EstadoSaque.ESPERAR_BOLA:
			a.direcao_desejada = Vector3.ZERO
			var f := contexto.fisica
			if f.velocidade.y > 1.0 and f.posicao.distance_to(a.posicao_fisica()) < 2.5:
				leitura.ler(f, _relogio)
				_saque = EstadoSaque.BATER
				_yaw_salto = frente_rede
				_yaw_plano = frente_rede
				_carga_plano = cfg.carga_salto_ataque
				_fase_salto = FaseSalto.ESPERA
				_bateu = false
				_pulou = false
				_v_desejada = 0.0
				_erro_vetor = Vector3.ZERO
				_t_erro_fim = _relogio
			elif _relogio - _t_lancou > 1.0:
				_saque = EstadoSaque.LANCAR
		EstadoSaque.BATER:
			if saque_em_salto:
				_executar_salto(dt)
			else:
				_bater_saque_em_pe(dt)


func _bater_saque_em_pe(dt: float) -> void:
	var a := atleta
	var o := _offset_contato(Atleta.Acao.SAQUE_BATER, _yaw_plano)
	var i := leitura.indice_descendo_ate(o.y, leitura.indice(_relogio))
	if i < 0:
		i = leitura.n - 1
	var p := leitura.pos[i]
	_mover_para(Vector3(p.x - o.x, 0, p.z - o.z), dt, _yaw_plano)
	if a.acao == Atleta.Acao.NENHUMA and _hora_do_contato(Atleta.Acao.SAQUE_BATER, true):
		a.iniciar_acao(Atleta.Acao.SAQUE_BATER)


func _parar(dt: float) -> void:
	atleta.direcao_desejada = Vector3.ZERO
	atleta.segurando_salto = false
	var b := contexto.fisica.posicao
	var pos := atleta.posicao_fisica()
	_girar(_yaw_para(Vector3(b.x - pos.x, 0, b.z - pos.z)), dt)


func _reiniciar_rally() -> void:
	_replanejar_em = -1.0
	_toque_do_time = 0
	chamou = false
	_limpar_criativo()
	if contexto.has_meta(_chave_jogada()):
		contexto.remove_meta(_chave_jogada())  # jogada do rally anterior não vale mais
	_pipe = false
	_isca = false
	_desloc_isca = Vector3.ZERO
	if _plano != Plano.FORMACAO:
		_plano = Plano.FORMACAO
		_saque = EstadoSaque.NADA
		_saque_decidido = false
		atleta.segurando_salto = false


func _cancelar_toque() -> void:
	if atleta.acao != Atleta.Acao.NENHUMA and atleta.acao != Atleta.Acao.BLOQUEIO:
		atleta.encerrar_acao()
	_plano = Plano.POSICIONAR
	_toque_do_time = 0
	_alvo_pos = atleta.posicao_fisica()
	_saque = EstadoSaque.NADA
	_limpar_criativo()
	_pipe = false
	_isca = false
	_desloc_isca = Vector3.ZERO
	if atleta.estado != Atleta.Estado.CARREGANDO:
		atleta.segurando_salto = false


# =================================================================== Utilitários

## Descrição (pt-BR) do sinal do corpo do ÚLTIMO ataque deste bot, para o feedback.
func descrever_sinal() -> String:
	return texto_sinal(ultima_intencao_ataque, sinal_honesto)


## Texto (pt-BR) de um sinal: 'tipo' = TaticaBot.TipoAtaque; 'honesto' = o corpo mostrou a
## direção real.
static func texto_sinal(tipo: int, honesto: bool) -> String:
	var sinais := {
		TaticaBot.TipoAtaque.DIAGONAL: "passada de fora para dentro, ombro e quadril virados para a diagonal",
		TaticaBot.TipoAtaque.PARALELA: "passada reta e ombro alinhado com a linha lateral (paralela)",
		TaticaBot.TipoAtaque.LARGADA: "braço freou no fim e o olhar foi para perto da rede (largada)",
		TaticaBot.TipoAtaque.EXPLORAR_BLOQUEIO: "ombro virado para fora, mirando a mão de fora do bloqueio",
	}
	var nomes := {
		TaticaBot.TipoAtaque.DIAGONAL: "diagonal", TaticaBot.TipoAtaque.PARALELA: "paralela",
		TaticaBot.TipoAtaque.LARGADA: "largada", TaticaBot.TipoAtaque.EXPLORAR_BLOQUEIO: "explorar o bloqueio",
	}
	if honesto:
		return "Sinal honesto: %s." % sinais.get(tipo, "")
	var isca := TaticaBot.tipo_isca(tipo as TaticaBot.TipoAtaque)
	return "Finta: o corpo mostrava %s, mas a bola foi de %s. Olhe o braço e o ombro no último instante." % [
		sinais.get(isca, ""), nomes.get(tipo, "")]


## Dispara a ação quando a bola estiver no ponto mais perto da zona de contato (próximo passo).
func _hora_do_contato(a: Atleta.Acao, exige_descendo: bool) -> bool:
	var f := contexto.fisica
	if exige_descendo and f.velocidade.y > 0.3:
		return false
	var rel := f.posicao - atleta.ponto_contato(a)
	var v := f.velocidade - atleta.velocidade
	var vv := v.length_squared()
	var t := 0.0
	if vv > 0.0001:
		t = -rel.dot(v) / vv
	if t > leitura.dt * 1.5:
		return false
	var d := rel.length() if t <= 0.0 else (rel + v * t).length()
	return d <= atleta.raio_contato(a) * cfg.fracao_raio_disparo


## Vetor do pé do atleta até o ponto de contato da ação, com o corpo virado para 'yaw_alvo'.
func _offset_contato(a: Atleta.Acao, yaw_alvo: float) -> Vector3:
	var o := atleta.ponto_contato(a) - atleta.posicao_fisica()
	return o.rotated(Vector3.UP, deg_to_rad(yaw_alvo - atleta.yaw))


func _altura_contato(a: Atleta.Acao) -> float:
	return atleta.ponto_contato(a).y - atleta.posicao_fisica().y


## Altura típica em que um atacante bate (para achar onde o levantamento vai ser atacado).
func _altura_ataque_ref() -> float:
	return atleta.config.alcance_em_pe() - 0.12 + atleta.config.impulsao * 0.9


func _mover_para(alvo: Vector3, dt: float, yaw_desejado: float) -> void:
	var a := atleta
	if not a.no_chao():
		a.direcao_desejada = Vector3.ZERO
		return
	var pos := a.posicao_fisica()
	var d := Vector3(alvo.x - pos.x, 0, alvo.z - pos.z)
	var dist := d.length()
	if dist < 0.06:
		a.direcao_desejada = Vector3.ZERO
		_girar(yaw_desejado, dt)
		return
	var dir := d / dist
	_girar(_yaw_para(dir) if dist > cfg.distancia_correr else yaw_desejado, dt)
	var vmax := _vel_max_dir(dir)
	var v := minf(vmax * cfg.fator_velocidade, sqrt(2.0 * a.config.frenagem * 0.6 * dist))
	a.direcao_desejada = dir * clampf(v / maxf(vmax, 0.1), 0.0, 1.0)


## Mesma elipse de velocidade do Atleta (frente > lado > trás) com o yaw atual.
func _vel_max_dir(dir: Vector3) -> float:
	var c := atleta.config
	var local := dir.rotated(Vector3.UP, -deg_to_rad(atleta.yaw))
	var frente := c.vel_max_frente if local.z < 0.0 else c.vel_max_tras
	var a := local.x * frente
	var b := local.z * c.vel_max_lateral
	var n := sqrt(a * a + b * b)
	if n < 0.0001:
		return frente
	return frente * c.vel_max_lateral / n


func _girar(yaw_alvo: float, dt: float) -> void:
	var dif := wrapf(yaw_alvo - atleta.yaw, -180.0, 180.0)
	var passo := cfg.vel_giro * dt
	atleta.yaw = wrapf(atleta.yaw + clampf(dif, -passo, passo), -180.0, 180.0)


static func _yaw_para(dir: Vector3) -> float:
	if Vector2(dir.x, dir.z).length() < 0.0001:
		return 0.0
	return rad_to_deg(atan2(-dir.x, -dir.z))


## Tempo (s) para um atleta chegar a um ponto: aceleração + velocidade máxima.
func _tempo_chegar_de(b: Atleta, p: Vector3) -> float:
	var pos := b.posicao_fisica()
	var t := _tempo_para_distancia(Vector2(p.x - pos.x, p.z - pos.z).length(), b.config)
	if b.estado == Atleta.Estado.CAIDO:
		t += b.config.tempo_levantar
	return t


func _tempo_para_distancia(d: float, c: ConfigAtleta) -> float:
	var v := c.vel_max_frente * cfg.fator_velocidade
	var d_acel := v * v / (2.0 * c.aceleracao)
	if d < d_acel:
		return sqrt(2.0 * d / c.aceleracao)
	return v / c.aceleracao + (d - d_acel) / v


## Distância andada agachado carregando o salto (a velocidade cai pela frenagem).
func _distancia_na_carga(v0: float, t: float) -> float:
	var c := atleta.config
	var v_fim := c.vel_max_frente * c.fator_vel_carregando
	if v0 <= v_fim:
		return v0 * t
	var t_freio := minf((v0 - v_fim) / c.frenagem, t)
	return v0 * t_freio - 0.5 * c.frenagem * t_freio * t_freio + (v0 - c.frenagem * t_freio) * (t - t_freio)


## Rapidez horizontal prevista na hora de soltar o salto.
func _vel_saida_prevista(t_carga: float) -> float:
	var c := atleta.config
	var v_fim := c.vel_max_frente * c.fator_vel_carregando
	var atual := Vector2(atleta.velocidade.x, atleta.velocidade.z).length()
	if atleta.estado == Atleta.Estado.CARREGANDO:
		return atual
	return maxf(_v_desejada - c.frenagem * t_carga, minf(_v_desejada, v_fim))


func _limitar_ao_meu_lado(p: Vector3) -> Vector3:
	var q := contexto.quadra
	var lx := q.meia_largura() + q.zona_livre_lateral - 0.3
	var zl := clampf(p.z * atleta.lado, 0.5, q.meio_comprimento() + q.zona_livre_fundo - 0.3)
	return Vector3(clampf(p.x, -lx, lx), 0, zl * atleta.lado)


func _limitar_decolagem(t: Vector3) -> Vector3:
	var q := contexto.quadra
	var minimo := cfg.distancia_min_rede_decolagem
	if _acao == Atleta.Acao.SAQUE_BATER:
		minimo = q.meio_comprimento() + 0.05
	elif contexto.papel(atleta) == ContextoJogo.Papel.LIBERO or _pipe:
		minimo = q.linha_ataque + 0.1  # jogador de fundo: decola atrás da linha de 3 m
	var zl := maxf(t.z * atleta.lado, minimo)
	return Vector3(t.x, 0, zl * atleta.lado)


func _vel_bola_em(i: int) -> float:
	if i < 1 or i >= leitura.n:
		return contexto.fisica.velocidade.length()
	return (leitura.pos[i] - leitura.pos[i - 1]).length() / leitura.dt


func _adversario_mais_perto(p: Vector3) -> Atleta:
	var melhor: Atleta = null
	var menor := INF
	for b in contexto.atletas:
		if b.lado == atleta.lado:
			continue
		var bp := b.posicao_fisica()
		var d := Vector2(bp.x - p.x, bp.z - p.z).length()
		if d < menor:
			menor = d
			melhor = b
	return melhor


func _afastar_de(p: Vector3) -> void:
	_alvo_pos = _longe_de(_alvo_pos, p)


func _longe_de(alvo: Vector3, p: Vector3) -> Vector3:
	var d := Vector3(alvo.x - p.x, 0, alvo.z - p.z)
	if d.length() >= cfg.distancia_afastar:
		return alvo
	if d.length() < 0.01:
		d = Vector3(1, 0, 0)
	var r := p + d.normalized() * cfg.distancia_afastar
	return Vector3(r.x, 0, r.z)


## Erro de leitura: sorteado ao ler a bola, encolhe até a fração residual na hora do contato.
func _setup_erro(t_total: float) -> void:
	var e := cfg.erro_leitura * 0.7
	_erro_vetor = Vector3(rng.randfn(0.0, e), 0, rng.randfn(0.0, e))
	_t_erro_total = maxf(t_total, 0.3)
	_t_erro_fim = _relogio + t_total


func _erro_atual() -> Vector3:
	var f := clampf((_t_erro_fim - _relogio) / _t_erro_total, 0.0, 1.0)
	return _erro_vetor * (cfg.fracao_erro_residual + (1.0 - cfg.fracao_erro_residual) * f)


func _mundo(local: Vector3) -> Vector3:
	return Formacao4x4.espelhar(local, atleta.lado)


func _local(mundo: Vector3) -> Vector3:
	return Formacao4x4.espelhar(mundo, atleta.lado)
