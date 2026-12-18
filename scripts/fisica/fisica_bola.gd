## Simulação pura da bola (sem nós da cena): gravidade, arrasto com crise do arrasto,
## efeito Magnus, flutuação do saque flutuante e colisões com chão, rede, antenas e postes.
## Determinística: a flutuação usa um gerador próprio com semente.
##
## Integração: Heun (RK2) com passo fixo. Escolhido em vez de Euler semi-implícito porque
## é exato para aceleração constante (queda livre sem ar bate com ½·g·t² sem erro de passo),
## custa só 2 avaliações de força e com dt = 1/120 o erro de trajetória fica bem abaixo de 1 cm.
##
## Eventos: depois de cada passo() leia `eventos` (máscara de bits do enum Evento) e os
## campos ponto_* (sem alocação de memória no passo).
class_name FisicaBola
extends RefCounted

enum Evento {
	NENHUM = 0,
	TOCOU_CHAO = 1,
	TOCOU_REDE = 2,
	TOCOU_ANTENA = 4,
	TOCOU_POSTE = 8,
	CRUZOU_REDE = 16,
}

## Forma do ruído da flutuação: harmônicos somados (multiplicador da frequência e peso).
const MULT_FREQ_RUIDO: Array[float] = [1.0, 1.9, 3.1]
const PESO_RUIDO: Array[float] = [1.0, 0.6, 0.35]
## Variação aleatória (±) de cada frequência sorteada no lançamento.
const VARIACAO_FREQ_RUIDO := 0.2
## Abaixo disto um vetor é tratado como nulo.
const EPSILON := 1e-6

var cfg: ConfigBola
var quadra: ConfigQuadra

# Estado
var posicao := Vector3.ZERO
var velocidade := Vector3.ZERO
## Velocidade angular (rad/s). Eixo +X com bola indo para +Z = topspin.
var giro := Vector3.ZERO
var tempo := 0.0
## Verdadeiro quando a bola parou de quicar e está rolando/parada no chão.
var em_repouso := false
## Desligue para simular sem flutuação (ex.: mira "ideal").
var flutuacao_ativa := true
## Multiplicador da flutuação nesta bola (saque flutuante de verdade = bem maior que 1).
var fator_flutuacao := 1.0

# Eventos do último passo (ou do último avancar()).
var eventos := 0
## Ponto de contato no chão (y = 0).
var ponto_chao := Vector3.ZERO
var ponto_rede := Vector3.ZERO
var ponto_antena := Vector3.ZERO
var ponto_poste := Vector3.ZERO
## Centro da bola ao cruzar o plano z = 0.
var ponto_cruzamento := Vector3.ZERO
## Cruzou inteira por dentro das antenas e acima da rede (espaço de cruzamento).
var cruzou_dentro := false
## -1: passou do lado z>0 para z<0; +1: de z<0 para z>0.
var sentido_cruzamento := 0

# Constantes derivadas da configuração
var _raio := 0.0
var _k_ar := 0.0 # ½·ρ·A / m
var _inercia := 0.0

# Internos
var _rng := RandomNumberGenerator.new()
var _freq_ruido := PackedFloat32Array()
var _fase_ruido := PackedFloat32Array()
var _soma_pesos_ruido := 0.0
var _p0 := Vector3.ZERO
var _acumulador := 0.0
var _sim: FisicaBola = null
# Resultado do voo simplificado (usado pela mira)
var _apice_voo := 0.0
var _ponto_voo := Vector3.ZERO


func _init(config_bola: ConfigBola, config_quadra: ConfigQuadra) -> void:
	cfg = config_bola
	quadra = config_quadra
	var n := MULT_FREQ_RUIDO.size()
	_freq_ruido.resize(n * 2)
	_fase_ruido.resize(n * 2)
	_soma_pesos_ruido = 0.0
	for p in PESO_RUIDO:
		_soma_pesos_ruido += p
	atualizar_constantes()


## Recalcula valores derivados (chame se mudar a ConfigBola durante o jogo).
func atualizar_constantes() -> void:
	_raio = cfg.raio()
	_k_ar = 0.5 * cfg.densidade_ar * cfg.area() / cfg.massa
	_inercia = cfg.inercia()


func raio() -> float:
	return _raio


## Reinicia o estado. A semente define o "desenho" da flutuação (mesma semente = mesma trajetória).
func lancar(pos: Vector3, vel: Vector3, giro_inicial := Vector3.ZERO, semente := 0, fator := 1.0) -> void:
	fator_flutuacao = fator
	posicao = pos
	velocidade = vel
	giro = giro_inicial
	tempo = 0.0
	em_repouso = false
	eventos = 0
	_acumulador = 0.0
	_sortear_ruido(semente)


func teve_evento(e: Evento) -> bool:
	return (eventos & e) != 0


## Avança `delta` segundos em passos fixos de cfg.dt_fisica (para usar no _physics_process).
## Os eventos de todos os passos ficam somados em `eventos`. Devolve quantos passos rodou.
func avancar(delta: float) -> int:
	_acumulador += delta
	var acumulados := 0
	var n := 0
	while _acumulador >= cfg.dt_fisica and n < cfg.max_passos_por_quadro:
		passo(cfg.dt_fisica)
		acumulados |= eventos
		_acumulador -= cfg.dt_fisica
		n += 1
	if n >= cfg.max_passos_por_quadro:
		_acumulador = 0.0
	eventos = acumulados
	return n


## Um passo de integração + colisões.
func passo(dt: float) -> void:
	eventos = 0
	_p0 = posicao
	var v0 := velocidade
	_integrar(dt)
	if not _colidir_rede():
		if not _colidir_antenas():
			_colidir_postes()
	_colidir_chao(v0, dt)
	_verificar_cruzamento()


## Simula uma cópia até o primeiro toque no chão.
## Devolve {ponto, tempo, caiu, cruzou_rede, cruzou_dentro, tocou_rede}.
## `tempo` é contado a partir de agora; se não cair em max_tempo, caiu = false.
func prever_queda(max_tempo := 5.0) -> Dictionary:
	if _sim == null:
		_sim = FisicaBola.new(cfg, quadra)
	_sim.copiar_de(self)
	var cruzou := false
	var dentro := false
	var tocou_rede := false
	var t := 0.0
	while t < max_tempo:
		_sim.passo(cfg.dt_fisica)
		t += cfg.dt_fisica
		if _sim.teve_evento(Evento.CRUZOU_REDE):
			cruzou = true
			dentro = _sim.cruzou_dentro
		tocou_rede = tocou_rede or _sim.teve_evento(Evento.TOCOU_REDE)
		if _sim.teve_evento(Evento.TOCOU_CHAO):
			return _resultado_queda(_sim.ponto_chao, t, true, cruzou, dentro, tocou_rede)
	return _resultado_queda(_sim.posicao, t, false, cruzou, dentro, tocou_rede)


func copiar_de(outra: FisicaBola) -> void:
	posicao = outra.posicao
	velocidade = outra.velocidade
	giro = outra.giro
	tempo = outra.tempo
	em_repouso = outra.em_repouso
	flutuacao_ativa = outra.flutuacao_ativa
	fator_flutuacao = outra.fator_flutuacao
	_freq_ruido = outra._freq_ruido.duplicate()
	_fase_ruido = outra._fase_ruido.duplicate()
	eventos = 0


# ---------------------------------------------------------------- Mira

## Acha a velocidade inicial (com módulo `velocidade_escalar`) que faz a bola descer em `alvo`
## (o centro da bola passando por alvo.y, normalmente alvo.y = raio). Considera arrasto, Magnus
## e a flutuação com a MESMA semente (lance depois com a mesma semente para cair no alvo; use
## outra semente para um saque "imperfeito"). Colisões (rede etc.) não são consideradas aqui.
## Devolve a solução mais baixa (tensa). Se o alvo estiver fora do alcance, devolve o lançamento
## de maior alcance na direção do alvo (melhor esforço).
static func resolver_lancamento(cfg_bola: ConfigBola, cfg_quadra: ConfigQuadra, origem: Vector3,
		alvo: Vector3, velocidade_escalar: float, giro_inicial := Vector3.ZERO, semente := 0) -> Vector3:
	var sim := FisicaBola.new(cfg_bola, cfg_quadra)
	var plano := alvo - origem
	plano.y = 0.0
	var distancia := plano.length()
	var angulo_alvo := atan2(plano.x, plano.z)
	var azimute := angulo_alvo
	var elevacao := 0.0
	for _i in cfg_bola.max_iteracoes_mira:
		elevacao = sim._achar_elevacao(origem, alvo, distancia, azimute, velocidade_escalar,
			giro_inicial, semente)
		var erro_az := sim._erro_azimute(origem, angulo_alvo)
		azimute += erro_az
		if absf(erro_az) * distancia < cfg_bola.tolerancia_mira:
			break
	return _direcao(azimute, elevacao) * velocidade_escalar


## Variante para levantamentos/lobs: em vez da velocidade, define a altura máxima (ápice) do
## centro da bola. Mesmo contrato do resolver_lancamento. O ápice é forçado a ficar pelo menos
## cfg.folga_apice acima da origem e do alvo.
static func resolver_por_altura(cfg_bola: ConfigBola, cfg_quadra: ConfigQuadra, origem: Vector3,
		alvo: Vector3, altura_maxima: float, giro_inicial := Vector3.ZERO, semente := 0) -> Vector3:
	var sim := FisicaBola.new(cfg_bola, cfg_quadra)
	var g := cfg_bola.gravidade
	var apice := maxf(altura_maxima, maxf(origem.y, alvo.y) + cfg_bola.folga_apice)
	var plano := alvo - origem
	plano.y = 0.0
	var distancia := plano.length()
	var angulo_alvo := atan2(plano.x, plano.z)
	var azimute := angulo_alvo
	# Chute inicial sem ar.
	var vy := sqrt(2.0 * g * (apice - origem.y))
	var tempo_voo := vy / g + sqrt(2.0 * (apice - alvo.y) / g)
	var vh := distancia / tempo_voo
	var vel := Vector3.ZERO
	for _i in cfg_bola.max_iteracoes_mira:
		vel = Vector3(sin(azimute) * vh, vy, cos(azimute) * vh)
		sim.lancar(origem, vel, giro_inicial, semente)
		var desceu := sim._voar_ate(alvo.y)
		var alcance := sim._alcance(origem)
		var erro_apice := apice - sim._apice_voo
		var erro_dist := distancia - alcance
		var erro_az := sim._erro_azimute(origem, angulo_alvo)
		if desceu and absf(erro_apice) < cfg_bola.tolerancia_mira \
				and absf(erro_dist) < cfg_bola.tolerancia_mira \
				and absf(erro_az) * distancia < cfg_bola.tolerancia_mira:
			break
		vy = maxf(vy + erro_apice * g / maxf(vy, EPSILON), EPSILON)
		if desceu and alcance > EPSILON:
			vh *= distancia / alcance
		azimute += erro_az
	return vel


static func _direcao(azimute: float, elevacao: float) -> Vector3:
	return Vector3(sin(azimute) * cos(elevacao), sin(elevacao), cos(azimute) * cos(elevacao))


## Busca a elevação mais baixa que acerta a distância (varredura para cima + regula falsi).
func _achar_elevacao(origem: Vector3, alvo: Vector3, distancia: float, azimute: float,
		vel: float, giro_inicial: Vector3, semente: int) -> float:
	var passo_el := deg_to_rad(cfg.passo_elevacao_graus)
	var el_min := deg_to_rad(cfg.elevacao_min_graus)
	var el_max := deg_to_rad(cfg.elevacao_max_graus)
	# Começa pela linha reta até o alvo (a gravidade faz cair antes) e desce se ainda passar.
	var a := clampf(atan2(alvo.y - origem.y, distancia), el_min, el_max)
	var fa := _erro_alcance(origem, alvo.y, distancia, azimute, a, vel, giro_inicial, semente)
	while fa > 0.0 and a > el_min:
		a = maxf(a - passo_el, el_min)
		fa = _erro_alcance(origem, alvo.y, distancia, azimute, a, vel, giro_inicial, semente)
	if fa >= 0.0:
		return a
	# Sobe até passar do alvo. Se o alcance começar a cair, o alvo é inalcançável.
	var b := a
	var fb := fa
	while fb < 0.0:
		if b >= el_max:
			return a
		var nb := minf(b + passo_el, el_max)
		var fnb := _erro_alcance(origem, alvo.y, distancia, azimute, nb, vel, giro_inicial, semente)
		if fnb < fb and fnb < 0.0:
			return b # passou do alcance máximo: melhor esforço
		a = b
		fa = fb
		b = nb
		fb = fnb
	return _regula_falsi(a, fa, b, fb, origem, alvo.y, distancia, azimute, vel, giro_inicial, semente)


## Método de Illinois (regula falsi que não emperra) entre a (curto) e b (longo).
func _regula_falsi(a: float, fa: float, b: float, fb: float, origem: Vector3, y_alvo: float,
		distancia: float, azimute: float, vel: float, giro_inicial: Vector3, semente: int) -> float:
	var c := b
	var lado := 0
	for _i in cfg.max_iteracoes_mira:
		c = (a * fb - b * fa) / (fb - fa)
		var fc := _erro_alcance(origem, y_alvo, distancia, azimute, c, vel, giro_inicial, semente)
		if absf(fc) < cfg.tolerancia_mira:
			return c
		if fc < 0.0:
			a = c
			fa = fc
			if lado == -1:
				fb *= 0.5
			lado = -1
		else:
			b = c
			fb = fc
			if lado == 1:
				fa *= 0.5
			lado = 1
	return c


## Alcance obtido − distância desejada (negativo = caiu antes ou nem chegou na altura).
func _erro_alcance(origem: Vector3, y_alvo: float, distancia: float, azimute: float,
		elevacao: float, vel: float, giro_inicial: Vector3, semente: int) -> float:
	lancar(origem, _direcao(azimute, elevacao) * vel, giro_inicial, semente)
	if not _voar_ate(y_alvo):
		return -distancia
	return _alcance(origem) - distancia


func _alcance(origem: Vector3) -> float:
	return Vector2(_ponto_voo.x - origem.x, _ponto_voo.z - origem.z).length()


## Quanto girar o azimute para corrigir: ângulo do alvo − ângulo de onde a bola caiu.
func _erro_azimute(origem: Vector3, angulo_alvo: float) -> float:
	var caiu := atan2(_ponto_voo.x - origem.x, _ponto_voo.z - origem.z)
	return angle_difference(caiu, angulo_alvo)


## Voo sem colisões até o centro descer por y_alvo. Guarda ápice e ponto em _apice_voo/_ponto_voo.
func _voar_ate(y_alvo: float) -> bool:
	_apice_voo = posicao.y
	_ponto_voo = posicao
	while tempo < cfg.tempo_max_voo:
		var anterior := posicao
		_integrar(cfg.dt_fisica)
		_apice_voo = maxf(_apice_voo, posicao.y)
		if velocidade.y < 0.0 and posicao.y <= y_alvo and anterior.y > y_alvo:
			var f := (anterior.y - y_alvo) / (anterior.y - posicao.y)
			_ponto_voo = anterior.lerp(posicao, f)
			return true
	_ponto_voo = posicao
	return false


func _resultado_queda(ponto: Vector3, t: float, caiu: bool, cruzou: bool, dentro: bool,
		tocou_rede: bool) -> Dictionary:
	return {
		"ponto": ponto, "tempo": t, "caiu": caiu,
		"cruzou_rede": cruzou, "cruzou_dentro": dentro, "tocou_rede": tocou_rede,
	}


# ---------------------------------------------------------------- Forças

## Passo de Heun (RK2): previsão por Euler e correção pela média das acelerações.
func _integrar(dt: float) -> void:
	var v0 := velocidade
	var a0 := _aceleracao(v0, tempo)
	var v_prev := v0 + a0 * dt
	var a1 := _aceleracao(v_prev, tempo + dt)
	velocidade = v0 + (a0 + a1) * (0.5 * dt)
	posicao += (v0 + v_prev) * (0.5 * dt)
	giro *= maxf(0.0, 1.0 - cfg.decaimento_giro * dt)
	tempo += dt


func _aceleracao(v: Vector3, t: float) -> Vector3:
	var a := Vector3(0.0, -cfg.gravidade, 0.0)
	var vel := v.length()
	if vel < EPSILON:
		return a
	a -= v * (_k_ar * _cd(vel) * vel)
	a += _magnus(v, vel)
	if flutuacao_ativa and cfg.intensidade_flutuacao > 0.0:
		a += _flutuacao(v, vel, t)
	return a


## Cd com transição suave na crise do arrasto.
func _cd(vel: float) -> float:
	var s := smoothstep(cfg.v_crise_inicio, cfg.v_crise_fim, vel)
	return lerpf(cfg.cd_baixa_vel, cfg.cd_alta_vel, s)


## F/m = k·C_L·|v|²·(ω̂ × v̂), com C_L = min(coef·r|ω|/|v|, cl_max).
func _magnus(v: Vector3, vel: float) -> Vector3:
	var w := giro.length()
	if w < EPSILON:
		return Vector3.ZERO
	var cl := minf(cfg.coef_magnus * _raio * w / vel, cfg.cl_max)
	return giro.cross(v) * (_k_ar * cl * vel / w)


## Força lateral suave e pseudoaleatória (saque flutuante), perpendicular à velocidade.
func _flutuacao(v: Vector3, vel: float, t: float) -> Vector3:
	var peso := _peso_flutuacao(vel)
	if peso <= 0.0:
		return Vector3.ZERO
	var frente := v / vel
	var lateral := Vector3.UP.cross(frente)
	if lateral.length_squared() < EPSILON:
		lateral = Vector3.RIGHT
	lateral = lateral.normalized()
	var vertical := frente.cross(lateral)
	var forca := _k_ar * cfg.intensidade_flutuacao * fator_flutuacao * vel * vel * peso
	return (lateral * _ruido(0, t) + vertical * _ruido(1, t)) * forca


## Forte com pouco giro e velocidade na faixa da crise do arrasto.
func _peso_flutuacao(vel: float) -> float:
	var peso_giro := 1.0 - smoothstep(0.0, cfg.giro_max_flutuacao, giro.length())
	var m := cfg.margem_vel_flutuacao
	var entrada := smoothstep(cfg.v_crise_inicio - m, cfg.v_crise_inicio, vel)
	var saida := 1.0 - smoothstep(cfg.v_crise_fim, cfg.v_crise_fim + m, vel)
	return peso_giro * entrada * saida


## Ruído suave em [-1, 1]: soma de senoides com frequências e fases sorteadas.
func _ruido(eixo: int, t: float) -> float:
	var soma := 0.0
	var n := PESO_RUIDO.size()
	for k in n:
		var i := eixo * n + k
		soma += PESO_RUIDO[k] * sin(TAU * _freq_ruido[i] * t + _fase_ruido[i])
	return soma / _soma_pesos_ruido


func _sortear_ruido(semente: int) -> void:
	_rng.seed = semente
	var n := MULT_FREQ_RUIDO.size()
	for eixo in 2:
		for k in n:
			var i := eixo * n + k
			var variacao := _rng.randf_range(1.0 - VARIACAO_FREQ_RUIDO, 1.0 + VARIACAO_FREQ_RUIDO)
			_freq_ruido[i] = cfg.frequencia_flutuacao * MULT_FREQ_RUIDO[k] * variacao
			_fase_ruido[i] = _rng.randf_range(0.0, TAU)


# ---------------------------------------------------------------- Colisões

## Rede: faixa |x| ≤ comprimento_rede/2, y entre (altura − faixa) e altura, em z = 0.
## Teste varrido (do ponto anterior ao atual), então não atravessa mesmo a 30 m/s.
## Abaixo da faixa não há nada: a bola passa por baixo.
func _colidir_rede() -> bool:
	var topo := quadra.altura_rede
	var base := topo - quadra.faixa_rede
	var meio_comp := quadra.comprimento_rede * 0.5
	var meia_esp := cfg.espessura_rede * 0.5
	if _colidir_face_rede(topo, base, meio_comp, _raio + meia_esp):
		return true
	return _colidir_fita(topo, base, meio_comp, _raio + meia_esp)


## Face da rede: entrada na "placa" |z| < d (d = raio + meia espessura).
func _colidir_face_rede(topo: float, base: float, meio_comp: float, d: float) -> bool:
	var lado := 1.0 if _p0.z >= 0.0 else -1.0
	var dist0 := _p0.z * lado
	var dist1 := posicao.z * lado
	if dist0 < d - cfg.folga_colisao or dist1 >= d:
		return false
	var t := clampf((dist0 - d) / (dist0 - dist1), 0.0, 1.0)
	var c := _p0.lerp(posicao, t)
	if absf(c.x) > meio_comp or c.y < base or c.y > topo:
		return false
	posicao = Vector3(c.x, c.y, lado * (d + cfg.folga_colisao))
	_refletir(Vector3(0.0, 0.0, lado), cfg.restituicao_rede, cfg.amortecimento_rede)
	_marcar_rede(c)
	return true


## Fita (bordo superior): cilindro ao longo de X em (y = topo, z = 0). Desvia a bola.
func _colidir_fita(topo: float, base: float, meio_comp: float, alcance: float) -> bool:
	var a := Vector2(_p0.y - topo, _p0.z)
	var b := Vector2(posicao.y - topo, posicao.z)
	var t := _tempo_contato(a, b, alcance)
	if t < 0.0:
		return false
	var c := _p0.lerp(posicao, t)
	if absf(c.x) > meio_comp or c.y < base:
		return false
	var n := Vector3(0.0, c.y - topo, c.z)
	n = n.normalized() if n.length_squared() > EPSILON else Vector3.UP
	posicao = c + n * cfg.folga_colisao
	_refletir(n, cfg.restituicao_rede, cfg.amortecimento_rede)
	_marcar_rede(c)
	return true


func _marcar_rede(c: Vector3) -> void:
	eventos |= Evento.TOCOU_REDE
	ponto_rede = Vector3(c.x, c.y, 0.0)


## Antenas: cilindros finos em x = ±largura/2, da altura da rede até altura + altura_antena_acima.
func _colidir_antenas() -> bool:
	var y0 := quadra.altura_rede
	var y1 := y0 + quadra.altura_antena_acima
	var r := quadra.diametro_antena * 0.5
	var x := quadra.meia_largura()
	var lado := 1.0 if posicao.x >= 0.0 else -1.0 # só a antena do lado onde a bola está
	if not _colidir_cilindro_vertical(lado * x, r, y0, y1, cfg.restituicao_antena):
		return false
	eventos |= Evento.TOCOU_ANTENA
	ponto_antena = Vector3(lado * x, clampf(posicao.y, y0, y1), 0.0)
	return true


## Postes: x = ±(largura/2 + distancia_postes), do chão até a altura da rede.
func _colidir_postes() -> bool:
	var r := quadra.diametro_poste * 0.5
	var x := quadra.meia_largura() + quadra.distancia_postes
	var lado := 1.0 if posicao.x >= 0.0 else -1.0 # só o poste do lado onde a bola está
	if not _colidir_cilindro_vertical(lado * x, r, 0.0, quadra.altura_rede, cfg.restituicao_poste):
		return false
	eventos |= Evento.TOCOU_POSTE
	ponto_poste = Vector3(lado * x, clampf(posicao.y, 0.0, quadra.altura_rede), 0.0)
	return true


## Cilindro vertical em (cx, z = 0). Pontas ignoradas (bola bate só na lateral).
func _colidir_cilindro_vertical(cx: float, raio_cil: float, y_min: float, y_max: float,
		restituicao: float) -> bool:
	var a := Vector2(_p0.x - cx, _p0.z)
	var b := Vector2(posicao.x - cx, posicao.z)
	var t := _tempo_contato(a, b, _raio + raio_cil)
	if t < 0.0:
		return false
	var c := _p0.lerp(posicao, t)
	if c.y < y_min or c.y > y_max:
		return false
	var n := Vector3(c.x - cx, 0.0, c.z)
	n = n.normalized() if n.length_squared() > EPSILON else Vector3.BACK
	posicao = c + n * cfg.folga_colisao
	_refletir(n, restituicao, 0.0)
	return true


## Primeiro t em [0, 1] em que o segmento a→b (2D) chega à distância `alcance` da origem; -1 se não.
func _tempo_contato(a: Vector2, b: Vector2, alcance: float) -> float:
	var d := b - a
	var c := a.length_squared() - alcance * alcance
	if c < 0.0:
		return 0.0 # já encostado (o _refletir só age se estiver se aproximando)
	var aa := d.length_squared()
	if aa < EPSILON:
		return -1.0
	var bb := 2.0 * a.dot(d)
	var disc := bb * bb - 4.0 * aa * c
	if disc < 0.0:
		return -1.0
	var t := (-bb - sqrt(disc)) / (2.0 * aa)
	return t if t >= 0.0 and t <= 1.0 else -1.0


## Reflete a componente normal (se estiver indo contra o objeto) e amortece a tangencial.
func _refletir(n: Vector3, restituicao: float, amortecimento: float) -> void:
	var vn := velocidade.dot(n)
	if vn >= 0.0:
		return
	var tangencial := velocidade - n * vn
	velocidade = tangencial * (1.0 - amortecimento) - n * (vn * restituicao)


## Chão (y = raio para o centro). Quique com restituição e atrito que gera giro; depois rola.
func _colidir_chao(v0: Vector3, dt: float) -> void:
	if posicao.y >= _raio:
		em_repouso = false
		return
	var f := 0.0
	if _p0.y > posicao.y:
		f = clampf((_p0.y - _raio) / (_p0.y - posicao.y), 0.0, 1.0)
	var vy_contato := lerpf(v0.y, velocidade.y, f)
	var c := _p0.lerp(posicao, f)
	if vy_contato > -cfg.vel_min_quique:
		if not em_repouso:
			_marcar_chao(c)
		_rolar(dt)
		return
	posicao = Vector3(c.x, _raio, c.z)
	velocidade.y = -vy_contato * cfg.restituicao_chao
	_atrito_quique(cfg.massa * (1.0 + cfg.restituicao_chao) * -vy_contato)
	_marcar_chao(c)


func _marcar_chao(c: Vector3) -> void:
	eventos |= Evento.TOCOU_CHAO
	ponto_chao = Vector3(c.x, 0.0, c.z)


## Impulso de atrito no ponto de contato (limitado por Coulomb e por parar o deslizamento).
func _atrito_quique(impulso_normal: float) -> void:
	var r_contato := Vector3(0.0, -_raio, 0.0)
	var desliza := velocidade + giro.cross(r_contato)
	desliza.y = 0.0
	var vel_desliza := desliza.length()
	if vel_desliza < EPSILON:
		return
	var massa_inv_efetiva := 1.0 / cfg.massa + _raio * _raio / _inercia
	var j := minf(cfg.atrito_chao * impulso_normal, vel_desliza / massa_inv_efetiva)
	var impulso := desliza * (-j / vel_desliza)
	velocidade += impulso / cfg.massa
	giro += r_contato.cross(impulso) / _inercia


## Rolando no chão: desacelera e mantém o giro de rolamento sem deslizar.
func _rolar(dt: float) -> void:
	em_repouso = true
	posicao.y = _raio
	velocidade.y = 0.0
	var vel := Vector2(velocidade.x, velocidade.z).length()
	var nova := vel - cfg.atrito_rolamento * cfg.gravidade * dt
	if nova <= cfg.vel_parada:
		velocidade = Vector3.ZERO
	else:
		velocidade *= nova / vel
	giro = Vector3(velocidade.z, 0.0, -velocidade.x) / _raio


## Cruzou o plano da rede (z = 0) sem tocar nela neste passo.
func _verificar_cruzamento() -> void:
	if eventos & Evento.TOCOU_REDE:
		return
	var z0 := _p0.z
	var z1 := posicao.z
	if not ((z0 > 0.0 and z1 <= 0.0) or (z0 < 0.0 and z1 >= 0.0)):
		return
	var c := _p0.lerp(posicao, z0 / (z0 - z1))
	eventos |= Evento.CRUZOU_REDE
	ponto_cruzamento = c
	sentido_cruzamento = -1 if z0 > 0.0 else 1
	var limite := quadra.meia_largura() - quadra.diametro_antena * 0.5 - _raio
	cruzou_dentro = absf(c.x) <= limite and c.y >= quadra.altura_rede
