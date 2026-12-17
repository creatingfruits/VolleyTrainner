## Contato atleta–bola: decide se a bola está na zona da ação ativa e calcula
## para onde ela vai, com erro que depende da qualidade (posição no contato,
## técnica, velocidade da bola que chega e ângulo do corpo). Usado igual pelo
## jogador e pelos bots — a diferença está só em quem escolhe o alvo.
class_name Contato
extends RefCounted

## Resultado de um contato (reaproveitado; sem alocar por passo).
class Resultado:
	var houve := false
	var acao: Atleta.Acao = Atleta.Acao.NENHUMA
	var qualidade := 0.0
	var velocidade := Vector3.ZERO
	var giro := Vector3.ZERO
	var duracao := 0.0
	var e_bloqueio := false


var cfg: ConfigContato
var cfg_bola: ConfigBola
var cfg_quadra: ConfigQuadra
var rng := RandomNumberGenerator.new()


func _init(contato: ConfigContato, bola: ConfigBola, quadra: ConfigQuadra, semente := 0) -> void:
	cfg = contato
	cfg_bola = bola
	cfg_quadra = quadra
	if semente == 0:
		rng.randomize()
	else:
		rng.seed = semente


## Qualidade 0–1 do contato se a bola estiver na zona; -1 se estiver fora.
func qualidade(atleta: Atleta, a: Atleta.Acao, pos_bola: Vector3) -> float:
	var d := pos_bola.distance_to(atleta.ponto_contato(a))
	var r := atleta.raio_contato(a)
	if d > r:
		return -1.0
	var posicao := 1.0 - (d / r) * (d / r)
	return clampf(posicao * lerpf(0.55, 1.0, atleta.config.tecnica), 0.0, 1.0)


## Tenta o contato agora. 'alvo' é o ponto no chão (ou na rede, para o levantamento)
## escolhido por quem controla o atleta. Preenche 'res' e devolve true se tocou.
func tentar(atleta: Atleta, fisica: FisicaBola, alvo: Vector3, res: Resultado) -> bool:
	res.houve = false
	var a := atleta.acao
	if a == Atleta.Acao.NENHUMA or a == Atleta.Acao.SAQUE_LANCAR:
		return false
	var q := qualidade(atleta, a, fisica.posicao)
	if q < 0.0:
		return false
	res.houve = true
	res.acao = a
	res.qualidade = q
	res.giro = Vector3.ZERO
	res.duracao = 0.0
	res.e_bloqueio = a == Atleta.Acao.BLOQUEIO
	match a:
		Atleta.Acao.MANCHETE:
			_manchete(atleta, fisica, alvo, q, cfg.apice_manchete, cfg.erro_manchete, res)
		Atleta.Acao.PEIXINHO:
			_manchete(atleta, fisica, alvo, q * 0.8, cfg.apice_peixinho, cfg.erro_peixinho, res)
		Atleta.Acao.TOQUE:
			_toque(atleta, fisica, alvo, q, res)
		Atleta.Acao.ATAQUE:
			_ataque(atleta, fisica, alvo, q, res)
		Atleta.Acao.SAQUE_BATER:
			_saque(atleta, fisica, alvo, q, res)
		Atleta.Acao.BLOQUEIO:
			_bloqueio(atleta, fisica, q, res)
	atleta.encerrar_acao()
	return true


## Lançamento da bola para o saque (a bola sai da mão para cima e um pouco à frente).
func lancar_saque(atleta: Atleta, fisica: FisicaBola, saque_em_salto: bool) -> void:
	var f := atleta.frente()
	var mao := atleta.posicao_fisica() + f * 0.3 + Vector3(0, atleta.config.altura * 0.85, 0)
	var vel := Vector3(0, cfg.vel_lancamento_saque, 0) + f * cfg.avanco_lancamento_saque
	if saque_em_salto:
		vel = vel * 1.25 + f * 1.2
	fisica.lancar(mao, vel, Vector3.ZERO, rng.randi())


# ---------------- Cálculos por tipo ----------------

func _erro(q: float, escala: float) -> Vector3:
	var e := (1.0 - q) * escala
	return Vector3(rng.randfn(0.0, e * 0.5), 0.0, rng.randfn(0.0, e * 0.5))


func _manchete(atleta: Atleta, fisica: FisicaBola, alvo: Vector3, q: float, apice: float, escala: float, res: Resultado) -> void:
	var vel_chegada := fisica.velocidade.length()
	var extra := maxf(vel_chegada - cfg.limite_vel_controle, 0.0) * cfg.erro_por_mps
	# Corpo virado para longe do alvo: a plataforma manda a bola torta.
	var para_alvo := Vector3(alvo.x - atleta.posicao_fisica().x, 0, alvo.z - atleta.posicao_fisica().z).normalized()
	var angulo := acos(clampf(atleta.frente().dot(para_alvo), -1.0, 1.0))
	extra += cfg.erro_por_angulo * clampf(angulo / (PI * 0.5), 0.0, 1.5)
	var destino := alvo + _erro(q, escala) + _erro(0.0, extra)
	destino.y = fisica.raio()
	var ap := maxf(apice * lerpf(0.75, 1.0, q), fisica.posicao.y + 0.5)
	res.velocidade = FisicaBola.resolver_por_altura(cfg_bola, cfg_quadra, fisica.posicao, destino, ap)


func _toque(atleta: Atleta, fisica: FisicaBola, alvo: Vector3, q: float, res: Resultado) -> void:
	var destino := alvo + _erro(q, cfg.erro_toque)
	destino.y = fisica.raio()
	var ap := maxf(cfg.apice_levantamento, fisica.posicao.y + 0.8)
	# Toque no ar perto da rede, de frente para o outro lado = largada.
	if not atleta.no_chao() and absf(atleta.posicao_fisica().z) < 1.5 and _alvo_do_outro_lado(atleta, alvo):
		ap = fisica.posicao.y + 0.7
	res.velocidade = FisicaBola.resolver_por_altura(cfg_bola, cfg_quadra, fisica.posicao, destino, ap)
	res.duracao = lerpf(cfg.duracao_toque_min, cfg.duracao_toque_max, 1.0 - q)


func _ataque(atleta: Atleta, fisica: FisicaBola, alvo: Vector3, q: float, res: Resultado) -> void:
	var vmax := atleta.config.ataque_kmh_max / 3.6
	var vel := vmax * lerpf(cfg.fracao_vel_ataque_min, 1.0, q)
	var destino := alvo + _erro(q, cfg.erro_ataque)
	destino.y = fisica.raio()
	res.giro = _giro_para_frente(fisica.posicao, destino, cfg.giro_ataque_rps)
	res.velocidade = _golpe(fisica.posicao, destino, vel, res.giro, q)


func _saque(atleta: Atleta, fisica: FisicaBola, alvo: Vector3, q: float, res: Resultado) -> void:
	var vmax := atleta.config.saque_kmh_max / 3.6
	var destino := alvo + _erro(q, cfg.erro_saque)
	destino.y = fisica.raio()
	if not atleta.no_chao():
		# Viagem: em salto, com giro para frente e mais velocidade.
		res.giro = _giro_para_frente(fisica.posicao, destino, cfg.giro_saque_viagem_rps)
		res.velocidade = _golpe(fisica.posicao, destino, vmax * lerpf(0.8, 1.15, q), res.giro, q)
	elif fisica.posicao.y < atleta.config.altura * 0.75:
		res.velocidade = FisicaBola.resolver_por_altura(cfg_bola, cfg_quadra, fisica.posicao, destino, cfg.apice_saque_por_baixo)
	else:
		# Flutuante: sem giro (a física aplica a flutuação).
		res.velocidade = _golpe(fisica.posicao, destino, vmax * lerpf(0.75, 1.0, q), Vector3.ZERO, q)


## Contato bom (qualidade ≥ limite) garante passar a rede; contato ruim pode ir na rede.
func _golpe(origem: Vector3, destino: Vector3, vel: float, giro: Vector3, q: float) -> Vector3:
	if q >= cfg.qualidade_garante_rede:
		return mirar_por_cima_da_rede(cfg_bola, cfg_quadra, origem, destino, vel, giro)
	return FisicaBola.resolver_lancamento(cfg_bola, cfg_quadra, origem, destino, vel, giro)


func _bloqueio(atleta: Atleta, fisica: FisicaBola, q: float, res: Resultado) -> void:
	var v := fisica.velocidade
	var sentido := -float(atleta.lado)  # o bloqueio devolve a bola para o lado adversário
	if q >= cfg.qualidade_bloqueio_ponto:
		# Mãos fechadas e invadindo: a bola volta para baixo na quadra de quem atacou.
		res.velocidade = Vector3(v.x * 0.3 + rng.randfn(0, 0.8), -absf(v.length()) * 0.25,
			sentido * absf(v.z) * cfg.amortecimento_bloqueio)
	else:
		# Bola espirra no bloqueio: sobe e segue para o lado de quem bloqueou (amortecida).
		res.velocidade = Vector3(v.x * 0.5 + rng.randfn(0, 2.0), 2.0 + absf(v.y) * 0.3 + rng.randf() * 2.0,
			v.z * (0.25 + rng.randf() * 0.3))


func _alvo_do_outro_lado(atleta: Atleta, alvo: Vector3) -> bool:
	return signf(alvo.z) != signf(float(atleta.lado))


## Mira um golpe que precisa passar a rede (saque, ataque, bola de graça): se a
## trajetória mais tensa bater na rede ou passar fora das antenas, reduz a velocidade
## (o que levanta a trajetória) até passar limpo. É o que um atleta faz para "garantir".
static func mirar_por_cima_da_rede(cb: ConfigBola, cq: ConfigQuadra, origem: Vector3, destino: Vector3,
		vel: float, giro := Vector3.ZERO, semente := 0, tentativas := 10, reducao := 0.92) -> Vector3:
	var sim := FisicaBola.new(cb, cq)
	var v := FisicaBola.resolver_lancamento(cb, cq, origem, destino, vel, giro, semente)
	for _i in tentativas:
		sim.lancar(origem, v, giro, semente)
		var r := sim.prever_queda()
		if r["cruzou_dentro"] and not r["tocou_rede"]:
			return v
		vel *= reducao
		v = FisicaBola.resolver_lancamento(cb, cq, origem, destino, vel, giro, semente)
	# Alvo curto demais para a trajetória tensa: usa uma parábola definida pelo ápice.
	var apice := maxf(cq.altura_rede, origem.y) + 0.6
	for _i in tentativas:
		v = FisicaBola.resolver_por_altura(cb, cq, origem, destino, apice, giro, semente)
		sim.lancar(origem, v, giro, semente)
		var r2 := sim.prever_queda()
		if r2["cruzou_dentro"] and not r2["tocou_rede"]:
			return v
		apice += 0.4
	return v


## Giro "para frente" (topspin): eixo horizontal perpendicular ao voo.
static func _giro_para_frente(origem: Vector3, alvo: Vector3, rps: float) -> Vector3:
	var dir := Vector3(alvo.x - origem.x, 0.0, alvo.z - origem.z).normalized()
	return Vector3.UP.cross(dir) * rps * TAU
