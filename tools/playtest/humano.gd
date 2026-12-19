## "Humano de mentira" para o playtest: joga o atleta do jogador SÓ pelo touch
## (joystick, arrasto para olhar e botões, via ControlesTouch), como uma pessoa:
## lê a bola com atraso de reação, anda até onde ela vai chegar, aperta os botões
## com erro de tempo e mira olhando. Também checa, a cada passo, se algum estado
## do jogador ficou preso (botão que para de funcionar, câmera lenta que não sai etc.).
extends Node


enum Plano { NADA, RECEBER, LEVANTAR, ATACAR, BLOQUEAR, SACAR }

## Dedos do touch (índices de InputEventScreenTouch).
const DEDO_JOY := 0
const DEDO_OLHAR := 1
const DEDO_BOTAO0 := 2
## Rapidez máxima do olhar (graus/s) e "pixels" por grau (1 / sensibilidade).
const GIRO_MAX := 260.0

var jogo: Node
var modo: Modo4x4
var jog: AtletaJogador
var ctl: ControlesTouch
var bola: Bola
var m
var rng := RandomNumberGenerator.new()
var leitura := LeituraBola.new()

## Cenário: "partida" (joga normal), "levantamento" (força opção/altura), "botoes" (aperta à toa).
var cenario := "partida"
var opcao_lev := 0  # Modo4x4.LEV_*
var altura_lev := 1  # 0 rápida, 1 média, 2 alta
## Habilidade do humano (0 = iniciante atrapalhado, 1 = bom).
var habilidade := 0.6
## Quanto tempo (s) o humano segura ATAQUE antes de soltar (mín, máx).
var carga_ataque_s := Vector2(0.12, 0.35)
## Chance de ir para a posição de ataque depois do 1º toque do time (1 = sempre; menos = fica parado,
## como um jogador que ainda não aprendeu a transição).
var transicao := 1.0
var _vai_transicao := true

var plano := Plano.NADA
var _replanejar_em := 0.0
var _ultimo_plano_t := 0.0
var _i_contato := -1
var _t_contato := 0.0
var _p_contato := Vector3.ZERO
var _pos_alvo := Vector3.ZERO
var _yaw_alvo := 0.0
var _pitch_alvo := -6.0
var _erro_pos := Vector3.ZERO
var _lead := 0.4  # antecedência do botão (s)
var _apertou_acao := false
var _repeticoes := 0
var _alvo_mira := Vector3.ZERO
## Ataque/bloqueio: aperta ATAQUE em t_press, solta em t_solta (tempo de jogo).
var _t_press := 0.0
var _t_solta := 0.0
var _segurando_ataque := false
var _saltou_neste_plano := false
var _tentativa: Dictionary = {}
## Saque.
var _t_saque_lancar := -1.0
var _t_saque_bater := -1.0
## Levantamento: escolhas já apertadas neste plano.
var _escolheu := false

## Touch: botões segurados (id -> [dedo, tempo de soltar em ms reais ou tempo de jogo]).
var _seg := {}
var _prox_dedo := DEDO_BOTAO0
var _joy_ativo := false
var _joy_centro := Vector2.ZERO
var _olhar_ativo := false

## Vigias de estado preso.
var _cont := {}
var _ts_baixo_desde_ms := -1
var _armada_desde := -1.0
var _acao_desde := -1.0
var _acao_anterior := Atleta.Acao.NENHUMA
var _sdeataque_desde := -1.0
var _fase_anterior := -1
var _mono_prox := 0.0
var _sonda: Dictionary = {}
var _segurava_antes := false
var _reach_max := 0.0
var _olhos_max := 0.0


func configurar(cena: Node, metricas, semente: int) -> void:
	jogo = cena
	modo = cena.modo
	jog = cena.jogador
	ctl = cena.controles
	bola = cena.bola
	m = metricas
	rng.seed = semente
	modo.contato_feito.connect(_ao_contato)
	modo.arbitro.ponto.connect(_ao_ponto)
	jog.saltou.connect(_ao_saltar)
	jog.aterrissou.connect(_ao_aterrissar)
	jog.acao_iniciada.connect(_ao_acao_iniciada)
	process_physics_priority = 100  # depois do Modo4x4: vê o estado já atualizado


# =================================================================== Touch

## Ação lógica (o que o humano quer fazer) -> botão que existe na tela (v0.6: um botão de ação).
const BOTAO_REAL := {&"manchete": &"acao", &"toque": &"acao", &"ataque": &"acao", &"saltar": &"acao",
	&"lev_passar": &"chip_b", &"lev_altura": &"chip_a"}
## Ações sem botão na tela (a direção do levantamento vem do olhar; só o teclado as tem).
var _logicos: Dictionary = {}


func _real(id: StringName) -> StringName:
	return BOTAO_REAL.get(id, id)


func _centro(id: StringName) -> Vector2:
	return ctl._centro_botao(ctl._botoes[_real(id)])


## Encosta o dedo no botão (como na tela). Devolve false se o botão não estava lá (escondido).
func apertar(id: StringName, segurar_s := 0.08) -> bool:
	if _seg.has(id):
		return false
	var real := _real(id)
	if real == &"acao":
		# Um dedo só no botão de ação: levanta o dedo de qualquer outra ação lógica antes.
		for outro in _seg.keys():
			if outro != id and _real(outro) == &"acao":
				soltar(outro)
	if not ctl._botoes.has(real):
		# Sem botão na tela (FRENTE/COSTAS vêm do olhar): só vale na hora de levantar, como se
		# o botão existisse; aciona a ação lógica direto (como o teclado).
		if not jogo._hora_de_levantar():
			m.inc("botao_escondido_" + str(id))
			return false
		jogo._ao_apertar(id)
		_seg[id] = [-1, -1.0 if segurar_s < 0.0 else modo.tempo + segurar_s]
		_logicos[id] = true
		m.inc("apertos")
		return true
	var b: Dictionary = ctl._botoes[real]
	if not b["visivel"]:
		m.inc("botao_escondido_" + str(id))
		return false
	if real == &"acao" and jogo._id_acao() != id:
		# O botão único escolheria outra ação: é assim que o jogador de verdade veria. Anota.
		m.inc("acao_contextual_%s_queria_%s" % [jogo._id_acao(), id])
	var e := InputEventScreenTouch.new()
	e.index = _prox_dedo
	e.position = _centro(id)
	e.pressed = true
	_prox_dedo = DEDO_BOTAO0 + (_prox_dedo - DEDO_BOTAO0 + 1) % 6
	var antes := ctl._dedos_botao.size()
	ctl._tratar_toque(e)
	if ctl._dedos_botao.size() == antes or ctl._dedos_botao.get(e.index, &"") != real:
		m.inc("toque_errou_botao_" + str(id))
		ctl._dedos_botao.erase(e.index)
		return false
	_seg[id] = [e.index, -1.0 if segurar_s < 0.0 else modo.tempo + segurar_s]
	m.inc("apertos")
	return true


func soltar(id: StringName) -> void:
	if not _seg.has(id):
		return
	if _logicos.has(id):
		_logicos.erase(id)
		jogo._ao_soltar(id)
		_seg.erase(id)
		return
	var e := InputEventScreenTouch.new()
	e.index = _seg[id][0]
	e.position = _centro(id)
	e.pressed = false
	ctl._tratar_toque(e)
	_seg.erase(id)


func segurando(id: StringName) -> bool:
	return _seg.has(id)


func _soltar_vencidos() -> void:
	for id in _seg.keys():
		var t: float = _seg[id][1]
		if t >= 0.0 and modo.tempo >= t:
			soltar(id)


## Joystick: vetor de tela (x direita, y trás), comprimento 0–1.
func mover(v: Vector2) -> void:
	var r := ctl.controles.raio_joystick * ctl.controles.tamanho_botoes
	if v.length() < 0.05:
		if _joy_ativo:
			var e := InputEventScreenTouch.new()
			e.index = DEDO_JOY
			e.position = _joy_centro
			e.pressed = false
			ctl._tratar_toque(e)
			_joy_ativo = false
		return
	if not _joy_ativo:
		_joy_centro = Vector2(ctl.size.x * 0.18, ctl.size.y * 0.62)
		var t := InputEventScreenTouch.new()
		t.index = DEDO_JOY
		t.position = _joy_centro
		t.pressed = true
		ctl._tratar_toque(t)
		_joy_ativo = true
	var d := InputEventScreenDrag.new()
	d.index = DEDO_JOY
	d.position = _joy_centro + v.limit_length(1.0) * r
	ctl._tratar_arrasto(d)


## Arrasta o dedo de olhar na direção de (yaw, pitch) desejados, com rapidez limitada.
func olhar_para(yaw_d: float, pitch_d: float, dt: float) -> void:
	var s := ctl.controles.sensibilidade
	var dy := wrapf(yaw_d - jog._yaw_alvo, -180.0, 180.0)
	var dp := pitch_d - jog._pitch_alvo
	var passo := GIRO_MAX * dt
	dy = clampf(dy, -passo, passo)
	dp = clampf(dp, -passo, passo)
	if absf(dy) < 0.05 and absf(dp) < 0.05:
		return
	if not _olhar_ativo:
		var t := InputEventScreenTouch.new()
		t.index = DEDO_OLHAR
		t.position = Vector2(ctl.size.x * 0.78, ctl.size.y * 0.2)
		t.pressed = true
		ctl._tratar_toque(t)
		_olhar_ativo = ctl._dedo_olhar == DEDO_OLHAR
		if not _olhar_ativo:
			m.inc("dedo_olhar_falhou")
			return
	var d := InputEventScreenDrag.new()
	d.index = DEDO_OLHAR
	# olhar(): yaw_alvo -= dx·s ; pitch_alvo -= dy·s (sem inverter).
	d.relative = Vector2(-dy / s, -dp / s)
	ctl._tratar_arrasto(d)


static func yaw_para(d: Vector3) -> float:
	return rad_to_deg(atan2(-d.x, -d.z))


## (yaw, pitch) para olhar um ponto no chão.
func mira_para(p: Vector3) -> Vector2:
	var o := jog.olhos.global_position
	var h := Vector3(p.x - o.x, 0, p.z - o.z)
	return Vector2(yaw_para(h), rad_to_deg(atan2(p.y - o.y, h.length())))


# =================================================================== Leitura

func _c() -> ContextoJogo:
	return modo.contexto


## Qual toque do meu time vem agora (1–3); 0 = não é nossa (mesma regra dos bots).
func _proximo_toque_meu() -> int:
	var c := _c()
	var u := c.ultimo_toque
	if u == null or u.lado != jog.lado:
		return 1
	if c.tipo_ultimo_toque == Atleta.Acao.BLOQUEIO:
		return 1
	if c.tipo_ultimo_toque == Atleta.Acao.SAQUE_BATER or c.tipo_ultimo_toque == Atleta.Acao.ATAQUE:
		return 0
	var k := c.toques_lado + 1
	return k if k <= 3 else 0


func _papel() -> int:
	return _c().papel(jog)


## Amostra da leitura (descendo, no meu lado) mais perto da altura h que eu alcanço a tempo.
func _interceptar(h: float, tol := 0.35) -> int:
	var agora := modo.tempo
	var melhor := -1
	var melhor_dif := INF
	var i := leitura.indice(agora) + 1
	var pj := jog.posicao_fisica()
	while i < leitura.n:
		var p := leitura.pos[i]
		if leitura.descendo(i) and p.z * jog.lado >= 0.2:
			if p.y < h - tol:
				break
			var dif := absf(p.y - h)
			if dif <= tol:
				var dist := Vector2(p.x - pj.x, p.z - pj.z).length()
				var t_chegar := 0.25 + dist / (jog.config.vel_max_frente * 0.8)
				if t_chegar <= leitura.tempo(i) - agora and dif < melhor_dif:
					melhor = i
					melhor_dif = dif
		i += 1
	if melhor < 0:
		melhor = leitura.indice_descendo_no_lado(h + tol, 0, jog.lado)
	return melhor


## Sou eu que vou nessa bola? (mais perto que os companheiros, ou chamaram por mim)
func _e_minha(p: Vector3) -> bool:
	var c := _c()
	if c.ultimo_toque == jog:
		return false  # acabei de tocar: não posso de novo (dois toques)
	var pj := jog.posicao_fisica()
	var minha := Vector2(p.x - pj.x, p.z - pj.z).length()
	# Bola perto: chama "MINHA!" mesmo que um bot já tenha chamado (os bots cedem).
	if minha < 1.5:
		return true
	if c.chamada != null and c.chamada != jog and c.chamada.lado == jog.lado:
		return false
	for a in c.atletas_do_lado(jog.lado):
		if a == jog or a == c.ultimo_toque:
			continue
		var pa := a.posicao_fisica()
		if Vector2(p.x - pa.x, p.z - pa.z).length() < minha - 0.3:
			return false
	return true


# =================================================================== Planejamento

func _replanejar() -> void:
	var c := _c()
	_ultimo_plano_t = modo.tempo
	if c.fase != ContextoJogo.Fase.BOLA_EM_JOGO or not bola.ativa:
		_novo_plano(Plano.NADA)
		return
	leitura.ler(bola.fisica, modo.tempo)
	var k := _proximo_toque_meu()
	var papel := _papel()
	var ataque_adv := c.ultimo_toque != null and c.ultimo_toque.lado != jog.lado and c.toques_lado >= 2 \
		and c.tipo_ultimo_toque != Atleta.Acao.ATAQUE
	# Adversário levantou: quem está na rede vai bloquear.
	if ataque_adv and absf(jog.posicao_fisica().z) < 2.0 and cenario != "levantamento":
		var ib := leitura.indice_descendo_no_lado(3.0, 0, -jog.lado, 0.0)
		if ib >= 0 and leitura.pos[ib].z * -jog.lado < 3.0:
			_plano_bloqueio(ib)
			return
	if k == 0:
		_novo_plano(Plano.NADA)
		return
	var h_man := jog.ponto_contato(Atleta.Acao.MANCHETE).y - jog.posicao_fisica().y
	var h_toq := jog.ponto_contato(Atleta.Acao.TOQUE).y - jog.posicao_fisica().y
	if k == 2 and c.ultimo_toque == jog:
		if jogo._hora_de_levantar():
			m.inc("UX_jogo_sugere_levantar_a_propria_recepcao")
		_novo_plano(Plano.NADA)
		return
	if k == 2 and papel == ContextoJogo.Papel.LEVANTADOR:
		var i := _interceptar(h_toq)
		if i < 0:
			i = _interceptar(h_man)
			if i >= 0:
				_plano_receber(i, Atleta.Acao.MANCHETE)
			else:
				_novo_plano(Plano.NADA)
			return
		_plano_levantar(i)
		return
	if k == 3 and papel != ContextoJogo.Papel.LIBERO and papel != ContextoJogo.Papel.LEVANTADOR:
		var h_att := _altura_ataque()
		var ia := leitura.indice_descendo_no_lado(h_att, 0, jog.lado, 0.2)
		if ia >= 0 and _e_minha(leitura.pos[ia]):
			_plano_ataque(ia, h_att)
			return
	var im := _interceptar(h_man)
	if im >= 0 and _e_minha(leitura.pos[im]):
		# Primeira bola alta e lenta: às vezes recebe de toque (como dá para fazer).
		_plano_receber(im, Atleta.Acao.MANCHETE)
		return
	_novo_plano(Plano.NADA)


func _novo_plano(p: Plano) -> void:
	if p != plano and plano == Plano.ATACAR and _segurando_ataque:
		soltar(&"ataque")
		_segurando_ataque = false
	plano = p
	_apertou_acao = false
	_repeticoes = 0
	_escolheu = false
	_saltou_neste_plano = false
	_alvo_mira = Vector3.ZERO
	# Erro de percepção (some com a habilidade).
	var e := lerpf(0.35, 0.08, habilidade)
	_erro_pos = Vector3(rng.randfn(0, e), 0, rng.randfn(0, e))
	_lead = rng.randf_range(0.12, 0.6)
	if rng.randf() < lerpf(0.15, 0.03, habilidade):
		_lead = rng.randf_range(0.95, 1.3)  # aperta cedo demais (antes da janela)


func _plano_receber(i: int, acao: Atleta.Acao) -> void:
	_novo_plano(Plano.RECEBER)
	_i_contato = i
	_p_contato = leitura.pos[i]
	_t_contato = leitura.tempo(i)
	var alvo := modo.alvo_jogador(acao) if _c().toques_lado < 2 or _proximo_toque_meu() < 3 \
		else Vector3(rng.randf_range(-3, 3), 0, -jog.lado * 5.0)
	if _proximo_toque_meu() == 3:
		alvo = Vector3(rng.randf_range(-3, 3), 0, -jog.lado * 5.0)
		_alvo_mira = alvo
	var dir := Vector3(alvo.x - _p_contato.x, 0, alvo.z - _p_contato.z).normalized()
	if dir.length() < 0.1:
		dir = Vector3(0, 0, -jog.lado)
	_yaw_alvo = yaw_para(dir)
	_pitch_alvo = -10.0
	_pos_alvo = _p_contato - dir * 0.45 + _erro_pos
	_tentativa = {"tipo": "recepcao", "t": _t_contato}
	apertar(&"chamar")


func _plano_levantar(i: int) -> void:
	_novo_plano(Plano.LEVANTAR)
	_i_contato = i
	_p_contato = leitura.pos[i]
	_t_contato = leitura.tempo(i)
	# Levantador de frente para a antena esquerda (como o bot).
	var dir := Vector3(-jog.lado, 0, 0)
	_yaw_alvo = yaw_para(dir)
	_pitch_alvo = 10.0
	_pos_alvo = _p_contato - dir * 0.25 + _erro_pos * 0.6
	_lead = rng.randf_range(0.12, 0.5)
	if cenario != "levantamento":
		# Jogando normal: escolhe como uma pessoa (mais pontas, às vezes fundo ou 2ª bola).
		opcao_lev = [0, 0, 1, 1, 2, 4][rng.randi() % 6]
		altura_lev = rng.randi() % 3


func _altura_ataque() -> float:
	return jog.config.alcance_em_pe() - 0.12 + jog.calcular_impulso(0.85, jog.config.vel_max_frente * 0.5) * 0.95


func _plano_ataque(i: int, h_att: float) -> void:
	_novo_plano(Plano.ATACAR)
	_i_contato = i
	_p_contato = leitura.pos[i]
	_t_contato = leitura.tempo(i)
	var meia := modo.quadra.meia_largura()
	var fundo := modo.quadra.meio_comprimento()
	# Alvo: diagonal ou paralela, dentro da quadra adversária (às vezes perto da linha).
	var x := rng.randf_range(-meia + 0.5, meia - 0.5)
	var z := -jog.lado * rng.randf_range(2.5, fundo - 0.6)
	_alvo_mira = Vector3(x, 0, z)
	var dir := Vector3(0, 0, -jog.lado)
	_yaw_alvo = yaw_para(Vector3(_alvo_mira.x - _p_contato.x, 0, _alvo_mira.z - _p_contato.z))
	_pitch_alvo = -15.0
	var decolagem := _p_contato - dir * 0.30 + _erro_pos * 0.5
	_pos_alvo = decolagem
	# Tempo: subida até o pico + carga (o humano aprende "mais ou menos").
	var impulso := jog.calcular_impulso(0.85, 2.0)
	var t_sub := sqrt(2.0 * impulso / Atleta.GRAVIDADE)
	var jit := lerpf(0.14, 0.05, habilidade)
	_t_solta = _t_contato - t_sub + rng.randfn(0, jit)
	_t_press = _t_solta - rng.randf_range(carga_ataque_s.x, carga_ataque_s.y)
	_tentativa = {"tipo": "ataque", "q": -1.0, "resultado": "sem_salto", "h": h_att}
	_dbg("ATQ plano P=%s t_c=%.2f agora=%.2f press=%.2f solta=%.2f pos=%s" % [_p_contato, _t_contato, modo.tempo, _t_press, _t_solta, jog.posicao_fisica()])
	apertar(&"chamar")


func _plano_bloqueio(ib: int) -> void:
	_novo_plano(Plano.BLOQUEAR)
	var p := leitura.pos[ib]
	_p_contato = p
	_t_contato = leitura.tempo(ib)
	_pos_alvo = Vector3(clampf(p.x, -3.5, 3.5) + rng.randfn(0, 0.25), 0, jog.lado * rng.randf_range(0.45, 0.8))
	_yaw_alvo = 0.0 if jog.lado > 0 else 180.0
	_pitch_alvo = 5.0
	var jit := lerpf(0.15, 0.06, habilidade)
	_t_solta = _t_contato - rng.randf_range(0.15, 0.35) + rng.randfn(0, jit)
	_t_press = _t_solta - rng.randf_range(0.15, 0.35)
	_tentativa = {"tipo": "bloqueio", "resultado": "sem_salto"}


# =================================================================== Execução

## O jogo mede a transição da câmera lenta em tempo REAL; aqui o tempo corre mais rápido
## (--fixed-fps), então finge que cada quadro durou 1/120 s de verdade.
func _process(_dt: float) -> void:
	if jogo != null:
		jogo._ultimo_tick_us = Time.get_ticks_usec() - int(1e6 / 120.0)


func _physics_process(dt: float) -> void:
	if modo == null:
		return
	var c := _c()
	_vigiar(dt)
	_soltar_vencidos()
	if c.fase != _fase_anterior:
		_ao_mudar_fase(_fase_anterior, c.fase)
		_fase_anterior = c.fase
	if cenario == "botoes":
		_macaco()
	if c.fase == ContextoJogo.Fase.SAQUE and c.sacador == jog:
		_executar_saque()
		return
	if c.fase != ContextoJogo.Fase.BOLA_EM_JOGO:
		mover(Vector2.ZERO)
		olhar_para(0.0 if jog.lado > 0 else 180.0, -6.0, dt)
		return
	if modo.tempo >= _replanejar_em and _replanejar_em > 0.0:
		_replanejar_em = 0.0
		_replanejar()
	elif plano != Plano.NADA and modo.tempo - _ultimo_plano_t > 0.3 and not _saltou_neste_plano \
			and jog.no_chao() and not _segurando_ataque:
		# Acompanha a bola (refina o ponto) sem mudar de ideia sobre quem vai.
		_refinar()
	match plano:
		Plano.NADA: _executar_base(dt)
		Plano.RECEBER: _executar_receber(dt)
		Plano.LEVANTAR: _executar_levantar(dt)
		Plano.ATACAR: _executar_ataque(dt)
		Plano.BLOQUEAR: _executar_bloqueio(dt)


func _refinar() -> void:
	_ultimo_plano_t = modo.tempo
	if plano != Plano.RECEBER and plano != Plano.LEVANTAR:
		return
	leitura.ler(bola.fisica, modo.tempo)
	var acao := Atleta.Acao.TOQUE if plano == Plano.LEVANTAR else Atleta.Acao.MANCHETE
	var h := jog.ponto_contato(acao).y - jog.posicao_fisica().y
	var i := _interceptar(h)
	if i < 0:
		return
	var d := _pos_alvo - _p_contato
	_p_contato = leitura.pos[i]
	_t_contato = leitura.tempo(i)
	_pos_alvo = _p_contato + d


## Anda até 'alvo' pelo joystick (relativo à câmera), devagar perto.
func _andar_ate(alvo: Vector3, vel_frac := 1.0) -> float:
	var p := jog.posicao_fisica()
	var d := Vector3(alvo.x - p.x, 0, alvo.z - p.z)
	var dist := d.length()
	if dist < 0.12:
		mover(Vector2.ZERO)
		return dist
	var local := d.normalized().rotated(Vector3.UP, -deg_to_rad(jog.yaw))
	var forca := clampf(dist / 0.8, 0.25, 1.0) * vel_frac
	mover(Vector2(local.x, local.z) * forca)
	return dist


func _base() -> Vector3:
	var c := _c()
	var f := modo.formacao
	var papel := _papel()
	var nosso := c.ultimo_toque != null and c.ultimo_toque.lado == jog.lado \
		and c.tipo_ultimo_toque != Atleta.Acao.ATAQUE
	if nosso:
		if not _vai_transicao:
			return jog.posicao_fisica()
		return f.posicao(f.transicao, papel, jog.lado)
	return f.posicao(f.defesa_meio, papel, jog.lado)


func _executar_base(dt: float) -> void:
	_andar_ate(_base(), 0.8)
	var b := bola.fisica.posicao
	var v := mira_para(b)
	olhar_para(v.x, clampf(v.y, -30, 40), dt)


func _executar_receber(dt: float) -> void:
	var agora := modo.tempo
	_andar_ate(_pos_alvo)
	olhar_para(_yaw_alvo, _pitch_alvo, dt)
	var falta := _t_contato - agora
	var dist := Vector2(_pos_alvo.x - jog.posicao_fisica().x, _pos_alvo.z - jog.posicao_fisica().z).length()
	# Não chega: mergulha.
	if dist > 1.1 and falta < 0.45 and falta > 0.15 and jog.no_chao() and rng.randf() < habilidade:
		mover(Vector2(0, -1))
		if apertar(&"peixinho"):
			m.inc("peixinhos")
			_novo_plano(Plano.NADA)
		return
	if not _apertou_acao and falta <= _lead:
		_apertou_acao = apertar(&"manchete")
		_t_press = agora
	elif _apertou_acao and modo.acao_armada_jogador == Atleta.Acao.NENHUMA and jog.acao == Atleta.Acao.NENHUMA \
			and falta > 0.05 and _repeticoes < 3 and agora - _t_press > 0.2:
		# Botão "não fez nada" (apertou cedo demais): aperta de novo.
		_repeticoes += 1
		m.inc("manchete_reapertos")
		apertar(&"manchete")
		_t_press = agora
	if falta < -0.6:
		_novo_plano(Plano.NADA)


func _executar_levantar(dt: float) -> void:
	var agora := modo.tempo
	_andar_ate(_pos_alvo)
	olhar_para(_yaw_alvo, _pitch_alvo, dt)
	var falta := _t_contato - agora
	if not _escolheu and jogo._hora_de_levantar() and falta < 1.2:
		_escolheu = true
		var id: StringName = [&"lev_frente", &"lev_costas", &"lev_fundo", &"lev_passar"][[0, 1, 2, 4].find(opcao_lev)]
		if modo.escolha_levantamento != opcao_lev:
			apertar(id)
		# Altura: toca no botão até mostrar a desejada.
		var voltas := (altura_lev - modo.altura_levantamento + 3) % 3
		for _v in voltas:
			soltar(&"lev_altura")
			apertar(&"lev_altura", 0.0)
			soltar(&"lev_altura")
		m.inc("lev_escolha_ok" if modo.escolha_levantamento == opcao_lev else "lev_escolha_falhou")
		m.inc("lev_altura_ok" if modo.altura_levantamento == altura_lev else "lev_altura_falhou")
	if opcao_lev == Modo4x4.LEV_PASSAR and _escolheu:
		# 2ª bola: o marcador "OUTRO LADO" segue o olhar; mira numa zona vazia do outro lado.
		if _alvo_mira == Vector3.ZERO:
			_alvo_mira = Vector3(rng.randf_range(-3.0, 3.0), 0, -jog.lado * rng.randf_range(1.5, 4.0))
		var v := mira_para(_alvo_mira)
		_yaw_alvo = v.x
		_pitch_alvo = v.y
	if not _apertou_acao and falta <= _lead:
		_apertou_acao = apertar(&"toque")
		_t_press = agora
	elif _apertou_acao and modo.acao_armada_jogador == Atleta.Acao.NENHUMA and jog.acao == Atleta.Acao.NENHUMA \
			and falta > 0.05 and _repeticoes < 3 and agora - _t_press > 0.2:
		_repeticoes += 1
		m.inc("toque_reapertos")
		apertar(&"toque")
		_t_press = agora
	if falta < -0.6:
		_novo_plano(Plano.NADA)


func _executar_ataque(dt: float) -> void:
	var agora := modo.tempo
	var p := jog.posicao_fisica()
	if jog.no_chao() and not _saltou_neste_plano:
		# Passada: começa ~2 m atrás e corre para a decolagem no fim.
		# Corre para a decolagem; espera lá se chegar cedo. Aperta ATAQUE no tempo planejado
		# ou quando já está a ~1 m da decolagem (como quem "pula no fim da passada").
		var falta_dist := _andar_ate(_pos_alvo)
		var y := yaw_para(Vector3(_alvo_mira.x - p.x, 0, _alvo_mira.z - p.z))
		olhar_para(y, -12.0, dt)
		if not _segurando_ataque and (agora >= _t_press or (falta_dist < 1.0 and agora >= _t_press - 0.25)):
			_segurando_ataque = apertar(&"ataque", -1.0)
			m.inc("ataque_apertou")
			if _segurando_ataque:
				_sonda = {"id": &"ataque", "t": agora, "esperado": "carregar"}
		elif _segurando_ataque and agora >= _t_solta:
			soltar(&"ataque")
			_segurando_ataque = false
		if agora > _t_contato + 0.5:
			_registrar_tentativa()
			_novo_plano(Plano.NADA)
		return
	# No ar (câmera lenta): mira olhando para o alvo.
	var v := mira_para(_alvo_mira)
	olhar_para(v.x, v.y, dt)
	_reach_max = maxf(_reach_max, jog.alcance_atual())
	_olhos_max = maxf(_olhos_max, jog.olhos.global_position.y)


func _executar_bloqueio(dt: float) -> void:
	var agora := modo.tempo
	if jog.no_chao() and not _saltou_neste_plano:
		_andar_ate(_pos_alvo, 0.5)
		olhar_para(_yaw_alvo, _pitch_alvo, dt)
		if not _segurando_ataque and agora >= _t_press:
			_segurando_ataque = apertar(&"ataque", -1.0)
		elif _segurando_ataque and agora >= _t_solta:
			soltar(&"ataque")
			_segurando_ataque = false
		if agora > _t_contato + 0.6:
			_registrar_tentativa()
			_novo_plano(Plano.NADA)
	else:
		mover(Vector2.ZERO)


func _executar_saque() -> void:
	var agora := modo.tempo
	mover(Vector2.ZERO)
	if _t_saque_lancar < 0.0:
		_t_saque_lancar = agora + rng.randf_range(0.6, 2.0)
		_alvo_mira = Vector3(rng.randf_range(-3, 3), 0, -jog.lado * rng.randf_range(3, 7.5))
	elif _t_saque_bater < 0.0 and agora >= _t_saque_lancar - 0.4 and not _escolheu:
		# Escolhe o tipo nos botões (se estiverem na tela).
		_escolheu = true
		var alvo_tipo := rng.randi() % 3
		var voltas := (alvo_tipo - int(modo.tipo_saque_jogador) + 3) % 3
		for _v in voltas:  # o botão pequeno troca o tipo a cada toque
			soltar(&"chip_a")
			apertar(&"chip_a", 0.0)
			soltar(&"chip_a")
		m.inc("saque_tipo_%d" % int(modo.tipo_saque_jogador))
	var v := mira_para(_alvo_mira)
	olhar_para(v.x, v.y, 1.0 / 120.0)
	if agora >= _t_saque_lancar and _t_saque_bater < 0.0:
		# Segura SACAR (barra de força) e solta perto da zona ideal, com erro humano.
		var z := Contato.zona_ideal(modo.tipo_saque_jogador)
		var forca := clampf((z.x + z.y) * 0.5 + rng.randfn(0, lerpf(0.2, 0.08, habilidade)), 0.05, 1.0)
		var segurar := forca * ctl.controles.tempo_barra_saque if "tempo_barra_saque" in ctl.controles else 0.08
		apertar(&"ataque", segurar)
		m.inc("saque_segurou")
		m.add("saque_forca_alvo", forca)
		_t_saque_bater = INF


func _ao_mudar_fase(de: int, para: int) -> void:
	if para == ContextoJogo.Fase.SAQUE:
		_escolheu = false
		_t_saque_lancar = -1.0
		_t_saque_bater = -1.0
		if modo.escolha_levantamento != -1:
			m.inc("BUG_escolha_lev_sobra_para_o_rally_seguinte")
	if para == ContextoJogo.Fase.BOLA_EM_JOGO:
		_replanejar_em = modo.tempo + _reacao()
	if de == ContextoJogo.Fase.BOLA_EM_JOGO:
		if plano == Plano.ATACAR or plano == Plano.BLOQUEAR:
			_registrar_tentativa()
		_novo_plano(Plano.NADA)
		for id in _seg.keys():
			if rng.randf() < 0.7:
				soltar(id)  # às vezes o dedo fica no botão durante o ponto


func _reacao() -> float:
	return rng.randf_range(0.18, 0.32) + (1.0 - habilidade) * 0.1


# =================================================================== Eventos

func _ao_contato(a: Atleta, acao: Atleta.Acao, q: float) -> void:
	if a.lado == jog.lado and _c().toques_lado == 1:
		_vai_transicao = rng.randf() < transicao
	if a == jog:
		m.registrar_contato_jogador(self, acao, q)
		if plano == Plano.RECEBER or plano == Plano.LEVANTAR:
			_novo_plano(Plano.NADA)
		if plano == Plano.ATACAR and not _tentativa.is_empty():
			_tentativa["resultado"] = "bateu" if acao == Atleta.Acao.ATAQUE else ("bloqueio" if acao == Atleta.Acao.BLOQUEIO else "outro_" + str(acao))
			_tentativa["q"] = q
		if plano == Plano.BLOQUEAR and acao == Atleta.Acao.BLOQUEIO:
			_tentativa["resultado"] = "tocou"
	else:
		m.registrar_contato_outro(self, a, acao, q)
	if _c().fase == ContextoJogo.Fase.BOLA_EM_JOGO:
		if not (a == jog and plano == Plano.ATACAR):
			var r := _reacao()
			if a != jog and a.lado == jog.lado and _c().toques_lado == 2:
				r *= 0.4  # atacante já espera o levantamento do próprio time
			_replanejar_em = modo.tempo + r


func _ao_ponto(vencedor: int, motivo: int, _d: String) -> void:
	m.registrar_ponto(self, vencedor, motivo)


func _ao_saltar(_i: float) -> void:
	_saltou_neste_plano = true
	_dbg("SALTO t=%.2f pos=%s vel=%s passada=%s plano=%s" % [modo.tempo, jog.posicao_fisica(), jog.velocidade, jog.salto_com_passada, Plano.keys()[plano]])
	m.inc("saltos")
	if plano == Plano.ATACAR and not _tentativa.is_empty():
		_tentativa["resultado"] = "no_ar_sem_bater"
		_tentativa["passada"] = jog.salto_com_passada
		_tentativa["z_decolagem"] = absf(jog.posicao_fisica().z)
		_tentativa["vel_decolagem"] = Vector2(jog.velocidade.x, jog.velocidade.z).length() / jog.config.conserva_horizontal_salto
		_tentativa["armou"] = modo.acao_armada_jogador == Atleta.Acao.ATAQUE
	if plano == Plano.BLOQUEAR and not _tentativa.is_empty():
		_tentativa["resultado"] = "saltou"


func _ao_aterrissar() -> void:
	if plano == Plano.ATACAR or plano == Plano.BLOQUEAR:
		_registrar_tentativa()
		_novo_plano(Plano.NADA)


func _ao_acao_iniciada(acao: Atleta.Acao) -> void:
	if plano == Plano.ATACAR and acao == Atleta.Acao.BLOQUEIO and not _tentativa.is_empty():
		_tentativa["virou_bloqueio"] = true
	if plano == Plano.BLOQUEAR and acao == Atleta.Acao.BLOQUEIO and not _tentativa.is_empty():
		_tentativa["bloqueio_ativou"] = true


func _registrar_tentativa() -> void:
	if _tentativa.is_empty():
		return
	if _tentativa.get("tipo", "") == "ataque":
		_tentativa["reach"] = _reach_max
		_tentativa["olhos"] = _olhos_max
	m.registrar_tentativa(self, _tentativa)
	_tentativa = {}
	_reach_max = 0.0
	_olhos_max = 0.0


# =================================================================== Botões à toa (cenário "botoes")

const IDS_MACACO := [&"ataque", &"saltar", &"manchete", &"toque", &"peixinho", &"chamar",
	&"lev_frente", &"lev_costas", &"lev_fundo", &"lev_passar", &"lev_altura"]


func _macaco() -> void:
	if modo.tempo < _mono_prox:
		return
	_mono_prox = modo.tempo + rng.randf_range(0.05, 0.6)
	var id: StringName = IDS_MACACO[rng.randi() % IDS_MACACO.size()]
	if _seg.has(id):
		soltar(id)
		return
	var estado := jog.estado
	_segurava_antes = jog.segurando_salto
	var ok := apertar(id, rng.randf_range(0.02, 0.9))
	if not ok:
		return
	m.inc("macaco_" + ContextoJogo.Fase.keys()[_c().fase])
	if estado == Atleta.Estado.PEIXINHO or estado == Atleta.Estado.CAIDO:
		m.inc("macaco_durante_peixinho")
	# Sonda de resposta: ATAQUE no chão (fora do saque) tem que começar a carregar o salto.
	var outro_dedo := false  # um botão de ação só: não há "outro dedo"
	if estado == Atleta.Estado.CHAO and not outro_dedo and not jogo._jogador_sacando() \
			and (id == &"ataque" or id == &"saltar") and jogo._id_acao() == &"ataque":
		_sonda = {"id": id, "t": modo.tempo, "esperado": "carregar", "segurava_antes": _segurava_antes}
	if id == &"peixinho" and estado == Atleta.Estado.CHAO:
		_mono_prox = modo.tempo + 0.15  # logo depois do mergulho, aperta mais coisa


# =================================================================== Vigias

func _contar_preso(chave: String, condicao: bool, limite_s: float, dt: float) -> void:
	var t: float = _cont.get(chave, 0.0)
	t = t + dt if condicao else 0.0
	_cont[chave] = t
	if condicao and t >= limite_s and t - dt < limite_s:
		m.bug(chave, self)


func _vigiar(dt: float) -> void:
	var armada := modo.acao_armada_jogador
	# 1. Ataque armado com o jogador já no chão (deveria apagar no mesmo passo).
	_contar_preso("armada_ataque_no_chao", armada == Atleta.Acao.ATAQUE and jog.estado == Atleta.Estado.CHAO, 0.05, dt)
	# 2. Ataque armado por muito tempo (ex.: caído depois do peixinho, câmera lenta junto).
	_contar_preso("armada_ataque_mais_de_2s", armada == Atleta.Acao.ATAQUE, 2.0, dt)
	# 3. Salto "segurado" sem nenhum dedo no SALTAR/ATAQUE.
	var dedo_salto := ctl.esta_segurando(&"acao") or ctl.esta_segurando(&"saltar") or ctl.esta_segurando(&"ataque")
	_contar_preso("segurando_salto_sem_dedo", jog.segurando_salto and not dedo_salto \
		and not modo.get("_saque_humano_ativo"), 0.1, dt)
	# 4. Carregando o salto sem segurar.
	_contar_preso("carregando_sem_segurar", jog.estado == Atleta.Estado.CARREGANDO and not jog.segurando_salto, 0.1, dt)
	# 5. "Salto de ataque" pendurado no chão (o próximo SALTAR viraria ataque/bloqueio).
	_contar_preso("salto_de_ataque_preso_no_chao", jogo._salto_de_ataque and jog.estado == Atleta.Estado.CHAO \
		and not ctl.esta_segurando(&"acao"), 0.5, dt)
	# 6. Ação aberta por tempo demais.
	_contar_preso("mesma_acao_aberta_mais_de_1_5s", jog.acao != Atleta.Acao.NENHUMA and jog.acao == _acao_anterior, 1.5, dt)
	_acao_anterior = jog.acao
	# 7. Câmera lenta sem ataque armado (tempo real, porque a transição usa tempo real).
	var agora_ms := Time.get_ticks_msec()
	# Toque/manchete armados com a bola em jogo também usam câmera lenta (de propósito, v0.6).
	var lenta_ok: bool = armada == Atleta.Acao.ATAQUE or ((armada == Atleta.Acao.TOQUE or armada == Atleta.Acao.MANCHETE) \
		and jogo.modo.contexto.fase == ContextoJogo.Fase.BOLA_EM_JOGO and jog.estado != Atleta.Estado.CAIDO)
	if Engine.time_scale < 0.99 and not lenta_ok:
		if _ts_baixo_desde_ms < 0:
			_ts_baixo_desde_ms = agora_ms
		elif agora_ms - _ts_baixo_desde_ms > 800 and not _cont.get("ts_reportado", false):
			_cont["ts_reportado"] = true
			m.bug("camera_lenta_presa", self)
	else:
		_ts_baixo_desde_ms = -1
		_cont["ts_reportado"] = false
	if Engine.time_scale < 0.99:
		m.add_tempo("tempo_camera_lenta_jogo", dt)
		if not jog.no_chao() or armada == Atleta.Acao.ATAQUE:
			pass
		else:
			m.add_tempo("camera_lenta_no_chao_jogo", dt)
		if jog.estado == Atleta.Estado.PEIXINHO or jog.estado == Atleta.Estado.CAIDO:
			m.add_tempo("camera_lenta_peixinho_caido_jogo", dt)
	# 8. Sonda: o botão respondeu?
	if not _sonda.is_empty() and modo.tempo - float(_sonda["t"]) > 0.02:
		if _sonda["esperado"] == "carregar":
			if jog.estado == Atleta.Estado.CARREGANDO or jog.estado == Atleta.Estado.AR:
				m.inc("sonda_ok")
			elif _sonda.get("segurava_antes", false):
				m.bug("botao_sem_resposta_salto_ja_segurado_sem_dedo", self)
			else:
				m.bug("botao_sem_resposta_" + str(_sonda["id"]) + "_" + Atleta.Estado.keys()[jog.estado], self)
		_sonda = {}


var debug := OS.has_environment("PLAYTEST_DEBUG")


func _dbg(t: String) -> void:
	if debug:
		print("  [humano] " + t)
