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
## Último ataque deste bot: intenção (TaticaBot.TipoAtaque) e se o corpo mostrou a direção
## real (true) ou fintou (false). Lidos pelas estatísticas/feedback depois de uma defesa.
var ultima_intencao_ataque: int = TaticaBot.TipoAtaque.DIAGONAL
var sinal_honesto := true
## O último levantamento deste bot foi de costas (para o corpo arquear).
var levantamento_de_costas := false

var _relogio := 0.0
var _replanejar_em := -1.0
var _reavaliar_em := 0.0
var _plano: Plano = Plano.FORMACAO
var _alvo_pos := Vector3.ZERO
var _toque_do_time := 0
var _dono: Atleta
var _pref := Vector3.ZERO
var _i_ref := -1
var _t_disponivel := 0.0

# Toque planejado
var _acao: Atleta.Acao = Atleta.Acao.NENHUMA
var _alvo_bola := Vector3.ZERO
var _i_contato := -1
var _yaw_plano := 0.0
var _peixinho := false
var _levantar_para := -1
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
	else:
		rng.seed = semente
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
		Plano.RECEBER, Plano.LEVANTAR: _executar_toque(dt)
		Plano.ATACAR: _executar_salto(dt)
		Plano.BLOQUEAR: _executar_bloqueio(dt)
		Plano.POSICIONAR: _executar_posicionar(dt)
		_: _parar(dt)


## Alvo que o jogo passa para Contato.tentar na ação atual deste bot.
func alvo_contato() -> Vector3:
	var a := atleta.acao
	if _plano == Plano.LEVANTAR and (a == Atleta.Acao.TOQUE or a == Atleta.Acao.MANCHETE or a == Atleta.Acao.PEIXINHO):
		return _alvo_levantamento_agora()
	return _alvo_bola


## Chamado pelo jogo depois de QUALQUER contato na bola (inclusive os deste bot).
func notificar_contato(quem: Atleta, _acao_contato: Atleta.Acao, _qualidade: float) -> void:
	if contexto.chamada == atleta:
		contexto.chamada = null
	chamou = false
	_toque_do_time = 0  # a situação mudou: nada de reavaliar com a leitura velha
	var reacao := maxf(0.05, cfg.tempo_reacao + rng.randfn(0.0, cfg.variacao_reacao))
	_t_ultimo_contato = _relogio
	if quem == atleta:
		reacao = 0.05
	elif _cobrindo and quem.lado != atleta.lado and _acao_contato == Atleta.Acao.BLOQUEIO:
		reacao *= cfg.fator_reacao_cobertura  # quem cobre já espera a bola voltar do bloqueio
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
	_alvo_bola = Formacao4x4.espelhar(TaticaBot.alvo_saque(cfg, contexto.quadra, rng), atleta.lado)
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
	if k == 1 and leitura.caiu:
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
	# Humano sem "MINHA!" até o prazo: com ajudar_humano, os bots tiram ele da escolha.
	var humano_fora := cfg.ajudar_humano and _relogio - _t_ultimo_contato >= cfg.prazo_ajuda_humano
	for b in contexto.atletas:
		if b.lado != atleta.lado or b == excluir:
			continue
		if humano_fora and e_humano(b):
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


## O atleta é o jogador humano (não controlado por bot)?
static func e_humano(b: Atleta) -> bool:
	return b is AtletaJogador and not (b as AtletaJogador).controlado_por_bot


func _custo(b: Atleta, k: int) -> float:
	var t := _tempo_chegar_de(b, _pref)
	var custo := t
	if t > _t_disponivel:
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
		ContextoJogo.Papel.PONTA_ESQUERDA:
			custo += cfg.penalidade_fora_da_zona * maxf(xl, 0.0)
		ContextoJogo.Papel.PONTA_DIREITA:
			custo += cfg.penalidade_fora_da_zona * maxf(-xl, 0.0)
	if not b.no_chao():
		custo += 1.0
	return custo


func _chamada_valida() -> Atleta:
	var c := contexto.chamada
	if c != null and c != atleta and c.lado == atleta.lado:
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
	_plano = Plano.BLOQUEAR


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
				if _tempo_chegar_de(atleta, q) <= leitura.tempo(i) - _relogio - cfg.margem_chegada:
					melhor = i
					melhor_dif = dif
		i += 2
	if melhor < 0:
		return false
	_acao = a
	_i_contato = melhor
	return true


func _tentar_peixinho() -> bool:
	var c := atleta.config
	var alcance := 0.45 + c.alcance_extra_peixinho + c.vel_peixinho * cfg.tempo_mergulho * 0.8
	var i := leitura.indice(_relogio) + 1
	while i < leitura.n:
		var p := leitura.pos[i]
		if leitura.descendo(i) and p.y <= 0.5 and p.z * atleta.lado >= 0.15:
			var pos := atleta.posicao_fisica()
			var falta := maxf(Vector2(p.x - pos.x, p.z - pos.z).length() - alcance, 0.0)
			var t_corrida := _tempo_para_distancia(falta, c)
			if t_corrida <= leitura.tempo(i) - _relogio - cfg.tempo_mergulho:
				_acao = Atleta.Acao.PEIXINHO
				_i_contato = i
				_peixinho = true
				return true
		i += 2
	return false


func _alvo_bola_livre() -> Vector3:
	return _mundo(Vector3(rng.randf_range(-2.5, 2.5), 0, -rng.randf_range(5.5, 7.0)))


# ---------------- Levantamento ----------------

func _planejar_levantamento() -> void:
	_levantar_para = _escolher_levantamento()
	if _levantar_para < 0:
		_planejar_recepcao(_alvo_bola_livre())
		return
	_plano = Plano.LEVANTAR
	levantamento_de_costas = contexto.papel(atleta) == ContextoJogo.Papel.LEVANTADOR \
		and _levantar_para == ContextoJogo.Papel.PONTA_DIREITA
	if contexto.papel(atleta) == ContextoJogo.Papel.LEVANTADOR:
		# Levantador de frente para a antena esquerda, de costas para a direita.
		_yaw_plano = _yaw_para(Vector3(-atleta.lado, 0, 0))
	else:
		var pa := formacao.posicao(formacao.pontos_ataque, _levantar_para, atleta.lado)
		var pos := atleta.posicao_fisica()
		_yaw_plano = _yaw_para(Vector3(pa.x - pos.x, 0, pa.z - pos.z))
	_peixinho = false
	# Líbero na zona de frente não levanta de toque (regra): só de manchete.
	var pode_toque := not (_libero_restrito() and _pref.z * atleta.lado < contexto.quadra.linha_ataque)
	if (pode_toque and _tentar_interceptar(Atleta.Acao.TOQUE)) or _tentar_interceptar(Atleta.Acao.MANCHETE):
		return
	if cfg.usar_peixinho and _tentar_peixinho():
		return
	_acao = Atleta.Acao.MANCHETE
	_i_contato = maxi(_i_ref, 1)


## Distribuição pelo passe: A = qualquer opção; B = as duas pontas; C = a ponta mais segura.
func _escolher_levantamento() -> int:
	var q := contexto.qualidade_ultimo_toque
	var zona := _mundo(formacao.zona_levantador)
	if Vector2(_pref.x - zona.x, _pref.z - zona.z).length() > 2.5:
		q = minf(q, cfg.qualidade_passe_b - 0.01)
	if contexto.papel(atleta) != ContextoJogo.Papel.LEVANTADOR:
		q = 0.0  # quem não é levantador manda bola alta (C)
	var papeis := [ContextoJogo.Papel.PONTA_ESQUERDA, ContextoJogo.Papel.PONTA_DIREITA, ContextoJogo.Papel.LIBERO]
	var pesos := PackedFloat32Array([cfg.peso_levantar_ponta_esquerda, cfg.peso_levantar_ponta_direita,
		cfg.peso_bola_fundo if q >= cfg.qualidade_passe_a and cfg.libero_ataca else 0.0])
	for j in 3:
		if not _atacante_pronto(papeis[j]):
			pesos[j] = 0.0
	if pesos[0] + pesos[1] + pesos[2] <= 0.0:
		return -1
	if q >= cfg.qualidade_passe_b:
		return papeis[TaticaBot.sortear(pesos, cfg.variedade_jogadas, rng)]
	# Passe C: a ponta disponível mais perto da bola (levantamento mais curto e seguro).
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


## Este bot é o líbero e segue a regra do líbero (não ataca acima da rede nem na frente)?
func _libero_restrito() -> bool:
	return contexto.papel(atleta) == ContextoJogo.Papel.LIBERO and not cfg.libero_ataca


func _atacante_pronto(papel: int) -> bool:
	var b := contexto.atleta_com_papel(atleta.lado, papel)
	if b == null or b == atleta:
		return false
	var pa := formacao.posicao(formacao.pontos_ataque, papel, atleta.lado)
	var p := b.posicao_fisica()
	return Vector2(pa.x - p.x, pa.z - p.z).length() <= cfg.distancia_max_atacante_pronto


## Alvo no chão do levantamento, calculado na hora do contato (a partir de onde a bola está).
func _alvo_levantamento_agora() -> Vector3:
	var att := contexto.atleta_com_papel(atleta.lado, _levantar_para)
	var pa := formacao.posicao(formacao.pontos_ataque, _levantar_para, atleta.lado)
	var h := 2.9
	if att != null:
		h = att.config.alcance_em_pe() - 0.12 + att.calcular_impulso(cfg.carga_salto_ataque, att.config.vel_max_frente * 0.4)
	var apice := cfg.apice_levantamento if atleta.acao == Atleta.Acao.TOQUE else cfg.apice_manchete * 0.9
	return TaticaBot.alvo_levantamento(contexto.fisica.posicao, pa, h, apice, contexto.fisica.raio())


# ---------------- Ataque ----------------

## Atacante que o levantamento procura: o dono do ponto de ataque mais perto de onde a bola desce.
func _atacante_do_levantamento() -> Atleta:
	var i := leitura.indice_descendo_no_lado(_altura_ataque_ref(), 0, atleta.lado)
	if i < 0:
		return null
	var p := leitura.pos[i]
	var melhor: Atleta = null
	var menor := 3.0
	for papel in [ContextoJogo.Papel.PONTA_ESQUERDA, ContextoJogo.Papel.PONTA_DIREITA, ContextoJogo.Papel.LIBERO]:
		if papel == ContextoJogo.Papel.LIBERO and (cfg.peso_bola_fundo <= 0.0 or not cfg.libero_ataca):
			continue
		var b := contexto.atleta_com_papel(atleta.lado, papel)
		if b == null or b == contexto.ultimo_toque:
			continue
		var pa := formacao.posicao(formacao.pontos_ataque, papel, atleta.lado)
		var d := Vector2(pa.x - p.x, pa.z - p.z).length()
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
	if p.z * atleta.lado > contexto.quadra.linha_ataque + 1.5:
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
	_tipo_ataque = TaticaBot.escolher_ataque(cfg, rng, bloqueio.x, bloqueio.y > 0.0)
	_acao = Atleta.Acao.TOQUE if _tipo_ataque == TaticaBot.TipoAtaque.LARGADA else Atleta.Acao.ATAQUE
	_alvo_bola = _mundo(TaticaBot.alvo_ataque(_tipo_ataque, pa, cfg, contexto.quadra, rng))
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
	if escolhido != null and e_humano(escolhido) and not cfg.ajudar_humano:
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
		atleta.iniciar_acao(Atleta.Acao.PEIXINHO)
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
		if not _bateu and a.acao == Atleta.Acao.NENHUMA and _hora_do_contato(_acao, false):
			a.iniciar_acao(_acao)
			_bateu = true
		_olhar_sinal()
		return
	if a.estado == Atleta.Estado.PEIXINHO or a.estado == Atleta.Estado.CAIDO:
		return
	if _pulou or _bateu:
		if contexto.ultimo_toque != atleta:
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
	var p := leitura.pos[i]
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
	elif contexto.papel(atleta) == ContextoJogo.Papel.LIBERO:
		minimo = q.linha_ataque + 0.1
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
