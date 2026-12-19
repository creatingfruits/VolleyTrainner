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
	## Saque: semente da flutuação (lance a bola com ela) e tipo (TipoSaque.Tipo; -1 = outro contato).
	var semente := 0
	var tipo_saque := -1
	## Saque: multiplicador da flutuação da bola (lance com FisicaBola.lancar(..., semente, fator)).
	var fator_flutuacao := 1.0
	## Ataque: força usada (0–1), se foi finta e o efeito (OpcoesAtaque.Efeito).
	var forca := 1.0
	var finta := false
	var efeito := 0
	## Ataque: golpe usado (OpcoesAtaque.Golpe). Bloqueio: a bola espirrou na mão e foi para fora.
	var golpe := 0
	var explorada := false
	## Contato sem apertar botão (bola bateu nas mãos levantadas ou no corpo).
	var passivo := false


var cfg: ConfigContato
var cfg_bola: ConfigBola
var cfg_quadra: ConfigQuadra
var rng := RandomNumberGenerator.new()
## Tipo do saque lançado agora (TipoSaque.Tipo); -1 = deduzir pela postura no contato.
var tipo_saque_atual := -1
## Escolhas do atacante da vez (força, finta, efeito). null = ataque padrão. Quem chama
## tentar() define antes (Modo4x4 faz isso para o jogador e para os bots).
var opcoes_ataque: OpcoesAtaque = null
## Último ataque batido (golpe e qualidade): o bloqueio lê isto para saber se foi explorado.
var golpe_ultimo_ataque := -1
var qualidade_ultimo_ataque := 0.0

## Semente usada para MIRAR o saque; a bola é lançada com outra semente, então a
## flutuação de verdade desvia um pouco do alvo (como no jogo real).
const SEMENTE_MIRA_SAQUE := 1
## A mira e a prévia do saque simulam com passo maior que o da física (mais leve; erro de
## poucos cm): multiplicadores do dt_fisica.
const MULT_PASSO_MIRA_SAQUE := 2.0
const MULT_PASSO_PREVIA := 3.0
## Busca da direção do saque: iterações, tolerância (m) e passo máximo da elevação (graus).
const ITERACOES_DIRECAO_SAQUE := 10
## Bola de segurança: quantas vezes aumenta a velocidade quando faltou alcance.
const TENTATIVAS_ALCANCE_LOB := 5
## Bola de segurança: erro de alcance (m) aceito; acima disso tenta outro ápice.
const TOLERANCIA_LOB_SAQUE := 0.25
## Bola de segurança: erro (m) somado ao candidato que não passa a rede com folga.
const PENALIDADE_REDE_LOB := 5.0
const TOLERANCIA_DIRECAO_SAQUE := 0.04
const PASSO_INICIAL_ELEVACAO_GRAUS := 1.0
const PASSO_MAX_ELEVACAO_GRAUS := 8.0
## Se a bola mirada cair curta demais, o atleta bate mais forte (dentro da zona ideal).
const TENTATIVAS_MIRA_SAQUE := 12
## Sem folga sobre a rede, reduz a velocidade por este fator e tenta de novo.
const REDUCAO_FOLGA_SAQUE := 0.9
## Bola de segurança (alvo curto): ápice acima da rede, subindo de tanto em tanto (m).
const ALTURA_EXTRA_SAQUE_SEGURO := 0.6
const AUMENTO_ALCANCE_SAQUE := 1.06
const TOLERANCIA_ALCANCE_SAQUE := 0.5
## Limite da velocidade "compensada" em relação à velocidade máxima do tipo.
const LIMITE_COMPENSACAO_SAQUE := 1.15
## Prévia da trajetória: no máximo T segundos.
const TEMPO_MAX_PREVIA := 4.0
## Tempo máximo simulado até o contato depois do lançamento (s).
const TEMPO_MAX_LANCAMENTO := 3.0
## Bola batida abaixo desta fração da altura do atleta (em pé) conta como saque por baixo.
const FRACAO_ALTURA_SAQUE_POR_BAIXO := 0.75
## Técnica 0 multiplica a qualidade por este fator (técnica 1 = 1).
const FATOR_TECNICA_MIN := 0.55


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
	# A "parede de mãos" vale para quem tem alcance extra de bloqueio (o jogador humano); os bots
	# seguem com a zona redonda de sempre (equilíbrio das partidas entre bots).
	if a == Atleta.Acao.BLOQUEIO and atleta.alcance_extra_bloqueio > 0.0:
		return _qualidade_bloqueio(atleta, pos_bola)
	var d := pos_bola.distance_to(atleta.ponto_contato(a))
	var r := atleta.raio_contato(a)
	if d > r:
		return -1.0
	var posicao := 1.0 - (d / r) * (d / r)
	return clampf(posicao * lerpf(0.55, 1.0, atleta.config.tecnica), 0.0, 1.0)


## Bloqueio: as mãos formam uma "parede" (largura das mãos × altura dos braços × um pouco de
## profundidade) em vez de uma bolinha: a bola que passa pelas mãos ou pelos antebraços é tocada.
## Melhor no meio das mãos, pior na ponta dos dedos.
func _qualidade_bloqueio(atleta: Atleta, pos_bola: Vector3) -> float:
	var centro := atleta.ponto_contato(Atleta.Acao.BLOQUEIO)
	var f := atleta.frente()
	var rel := pos_bola - centro
	var largura := cfg.meia_largura_maos + cfg.folga_mao_bloqueio_m + atleta.alcance_extra_bloqueio
	var lat := absf(rel.dot(f.cross(Vector3.UP)))
	if lat > largura or rel.y > cfg.folga_mao_bloqueio_m + 0.1 \
			or rel.y < -cfg.altura_bracos - cfg.folga_mao_bloqueio_m \
			or absf(rel.dot(f)) > cfg.profundidade_maos_bloqueio_m + cfg.folga_mao_bloqueio_m:
		return -1.0
	var borda := lat / largura
	return clampf((1.0 - borda * borda) * lerpf(0.55, 1.0, atleta.config.tecnica), 0.05, 1.0)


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
	res.semente = 0
	res.tipo_saque = -1
	res.fator_flutuacao = 1.0
	res.forca = 1.0
	res.finta = false
	res.efeito = 0
	match a:
		Atleta.Acao.MANCHETE:
			_manchete(atleta, fisica, alvo, q, cfg.apice_manchete, cfg.erro_manchete, res)
		Atleta.Acao.PEIXINHO:
			_peixinho(atleta, fisica, alvo, q, res)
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
## Assinatura antiga (bots): sem 'tipo' mantém o lançamento de sempre e o tipo é deduzido
## pela postura no contato. Com 'tipo' (TipoSaque.Tipo) usa o lançamento certo do tipo.
func lancar_saque(atleta: Atleta, fisica: FisicaBola, saque_em_salto: bool, tipo := -1) -> void:
	if tipo >= 0:
		iniciar_saque_humano(atleta, fisica, tipo)
		return
	tipo_saque_atual = -1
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


## Peixinho: salvar a bola é jogá-la para CIMA, perto de onde ela estava, puxando só um pouco
## para o alvo (meio da quadra/levantador). Assim dá tempo de um colega chegar nela.
func _peixinho(atleta: Atleta, fisica: FisicaBola, alvo: Vector3, q: float, res: Resultado) -> void:
	var p := fisica.posicao
	var para_alvo := Vector3(alvo.x - p.x, 0.0, alvo.z - p.z)
	var destino := p + para_alvo.limit_length(cfg.dist_max_peixinho_m)
	# Erro pequeno: pior contato = espalha um pouco mais, mas sem mandar a bola longe.
	destino += _erro(q, cfg.erro_peixinho).limit_length(cfg.dist_max_peixinho_m)
	# Nunca manda para o outro lado sem querer (a bola salva fica do lado de quem mergulhou).
	if destino.z * float(atleta.lado) < cfg.dist_min_rede_levantamento:
		destino.z = cfg.dist_min_rede_levantamento * float(atleta.lado)
	destino.y = fisica.raio()
	var ap := maxf(cfg.apice_peixinho * lerpf(0.85, 1.0, q), p.y + 1.5)
	res.velocidade = FisicaBola.resolver_por_altura(cfg_bola, cfg_quadra, p, destino, ap)


func _toque(atleta: Atleta, fisica: FisicaBola, alvo: Vector3, q: float, res: Resultado) -> void:
	# Bola forte vinda do adversário recebida de toque (ex.: ataque na altura da cabeça) é
	# difícil de controlar. Passe do próprio time (indo para a rede) não entra.
	var extra := 0.0
	if fisica.velocidade.z * float(atleta.lado) > 0.0:
		extra = maxf(fisica.velocidade.length() - cfg.limite_vel_controle, 0.0) * cfg.erro_por_mps
	var destino := alvo + _erro(q, cfg.erro_toque) + _erro(0.0, extra)
	destino.y = fisica.raio()
	# Levantamento (alvo do próprio lado): o erro não joga a bola colada/por cima da rede.
	if not _alvo_do_outro_lado(atleta, alvo):
		destino.z = float(atleta.lado) * maxf(destino.z * float(atleta.lado), cfg.dist_min_rede_levantamento)
	var apice_base := cfg.apice_levantamento if opcoes_ataque == null or opcoes_ataque.apice < 0.0 else opcoes_ataque.apice
	var ap := maxf(apice_base, fisica.posicao.y + 0.8)
	# Toque no ar perto da rede, de frente para o outro lado = largada.
	if not atleta.no_chao() and absf(atleta.posicao_fisica().z) < 1.5 and _alvo_do_outro_lado(atleta, alvo):
		ap = fisica.posicao.y + 0.7
	res.velocidade = FisicaBola.resolver_por_altura(cfg_bola, cfg_quadra, fisica.posicao, destino, ap)
	res.duracao = lerpf(cfg.duracao_toque_min, cfg.duracao_toque_max, 1.0 - q)


func _ataque(atleta: Atleta, fisica: FisicaBola, alvo: Vector3, q: float, res: Resultado) -> void:
	var op := opcoes_ataque
	if op != null and op.finta:
		_finta(atleta, fisica, alvo, q, res)
		golpe_ultimo_ataque = -1
		return
	var vmax := atleta.config.ataque_kmh_max / 3.6
	var forca := 1.0 if op == null else clampf(op.forca, 0.5, 1.0)
	var golpe := OpcoesAtaque.Golpe.CORTADA if op == null else op.golpe
	var vel := vmax * lerpf(cfg.fracao_vel_ataque_min, 1.0, q) * forca
	# Mais suave = mais preciso: o erro de mira encolhe com a força.
	var erro := cfg.erro_ataque * lerpf(cfg.erro_forca_minima, 1.0, (forca - 0.5) / 0.5)
	var efeito := OpcoesAtaque.Efeito.RETO if op == null else op.efeito
	res.forca = forca
	res.golpe = golpe
	golpe_ultimo_ataque = golpe
	qualidade_ultimo_ataque = q
	match golpe:
		OpcoesAtaque.Golpe.EXPLORAR:
			if op.passagem != Vector3.INF:
				_explorar(fisica, op.passagem, vmax * lerpf(cfg.fracao_vel_ataque_min, 1.0, q), q, res)
				res.efeito = efeito
				return
			# Sem bloqueio no ar: paralela forte, rente à lateral do lado do alvo.
			var hw := cfg_quadra.meia_largura() - cfg.margem_paralela_explorar
			alvo.x = hw * (signf(alvo.x) if absf(alvo.x) > 0.01 else 1.0)
		OpcoesAtaque.Golpe.CORTE:
			vel = vmax * cfg.fracao_vel_corte * lerpf(0.85, 1.0, q)
			# Ângulo fechado: cai curto (perto da rede) e perto da lateral mirada.
			var zmax := cfg.dist_max_corte
			alvo.z = signf(alvo.z) * minf(absf(alvo.z), zmax) if absf(alvo.z) > 0.01 else -float(atleta.lado) * zmax
			efeito = OpcoesAtaque.Efeito.BAIXO
		OpcoesAtaque.Golpe.MEIA:
			vel = vmax * cfg.fracao_vel_meia * lerpf(0.85, 1.0, q)
			alvo.z = signf(alvo.z) * maxf(absf(alvo.z), cfg.dist_min_meia) if absf(alvo.z) > 0.01 else -float(atleta.lado) * cfg.dist_min_meia
			erro *= cfg.erro_forca_minima
			efeito = OpcoesAtaque.Efeito.BAIXO
	var destino := alvo + _erro(q, erro)
	destino.y = fisica.raio()
	res.giro = _giro_do_golpe(fisica.posicao, destino, efeito, golpe)
	res.velocidade = _golpe(fisica.posicao, destino, vel, res.giro, q)
	res.efeito = efeito


## EXPLORAR o bloqueio: bola reta e forte que passa pelo ponto da mão do bloqueador. Conta direta
## (sem ar; o trecho até a rede é curto): v = d/t + g·t/2 na vertical.
func _explorar(fisica: FisicaBola, passagem: Vector3, vel: float, q: float, res: Resultado) -> void:
	var e := (1.0 - q) * cfg.erro_explorar
	var p := passagem + Vector3(rng.randfn(0.0, e), rng.randfn(0.0, e * 0.5), 0.0)
	var d := p - fisica.posicao
	var t := maxf(d.length() / maxf(vel, 1.0), 0.05)
	res.velocidade = d / t + Vector3(0.0, cfg_bola.gravidade * t * 0.5, 0.0)
	res.giro = Vector3.ZERO


## Giro conforme o golpe: corte com giro de lado e para frente (fecha o ângulo), meia com
## muito giro para frente (mergulha), cortada pelo efeito escolhido.
func _giro_do_golpe(origem: Vector3, destino: Vector3, efeito: OpcoesAtaque.Efeito, golpe: OpcoesAtaque.Golpe) -> Vector3:
	match golpe:
		OpcoesAtaque.Golpe.CORTE:
			return _giro_para_frente(origem, destino, cfg.giro_corte_rps)
		OpcoesAtaque.Golpe.MEIA:
			return _giro_para_frente(origem, destino, cfg.giro_meia_rps)
	return _giro_do_ataque(origem, destino, efeito)


## Giro da cortada: normal (para frente), de lado (a bola curva) ou muito para frente (mergulha).
func _giro_do_ataque(origem: Vector3, destino: Vector3, efeito: OpcoesAtaque.Efeito) -> Vector3:
	match efeito:
		OpcoesAtaque.Efeito.ESQUERDA:
			return Vector3.UP * cfg.giro_ataque_lado_rps * TAU  # curva para a esquerda de quem ataca
		OpcoesAtaque.Efeito.DIREITA:
			return Vector3.DOWN * cfg.giro_ataque_lado_rps * TAU
		OpcoesAtaque.Efeito.BAIXO:
			return _giro_para_frente(origem, destino, cfg.giro_ataque_baixo_rps)
	return _giro_para_frente(origem, destino, cfg.giro_ataque_rps)


## Finta: toque macio com a ponta dos dedos por cima do bloqueio. A bola sobe pouco acima da
## rede e cai curta no alvo; a mão da quebra é mais precisa quanto melhor o contato.
func _finta(atleta: Atleta, fisica: FisicaBola, alvo: Vector3, q: float, res: Resultado) -> void:
	var destino := alvo + _erro(q, cfg.erro_finta)
	destino.y = fisica.raio()
	var apice := maxf(cfg_quadra.altura_rede + cfg.apice_finta_extra, fisica.posicao.y + 0.25)
	res.velocidade = FisicaBola.resolver_por_altura(cfg_bola, cfg_quadra, fisica.posicao, destino, apice)
	res.giro = Vector3.ZERO
	res.duracao = lerpf(cfg.duracao_toque_min, cfg.duracao_toque_max, 1.0 - q) * 0.5
	res.forca = 0.3
	res.finta = true


## Saque vindo do tentar() (bots). Se o lançamento disse o tipo (lancar_saque com 'tipo'),
## usa o mesmo modelo do jogador com a força no meio da zona ideal e o erro pela qualidade.
## Sem tipo (assinatura antiga), mantém o saque antigo dos bots, que é o calibrado nos testes
## de equilíbrio dos bots.
func _saque(atleta: Atleta, fisica: FisicaBola, alvo: Vector3, q: float, res: Resultado) -> void:
	if tipo_saque_atual >= 0:
		_bater_saque(fisica.posicao, alvo, tipo_saque_atual, TipoSaque.dados(tipo_saque_atual).centro_zona(), q, res)
		tipo_saque_atual = -1
		return
	res.tipo_saque = _deduzir_tipo_saque(atleta, fisica)
	res.semente = 0  # sem sortear: não muda a sequência aleatória calibrada dos bots
	var vmax := atleta.config.saque_kmh_max / TipoSaque.KMH_POR_MS
	var destino := alvo + _erro(q, cfg.erro_saque)
	destino.y = fisica.raio()
	match res.tipo_saque:
		TipoSaque.Tipo.VIAGEM:
			# Viagem: em salto, com giro para frente e mais velocidade.
			res.giro = _giro_para_frente(fisica.posicao, destino, cfg.giro_saque_viagem_rps)
			res.velocidade = _golpe(fisica.posicao, destino, vmax * lerpf(0.8, 1.15, q), res.giro, q)
		TipoSaque.Tipo.POR_BAIXO:
			res.velocidade = FisicaBola.resolver_por_altura(cfg_bola, cfg_quadra, fisica.posicao, destino, cfg.apice_saque_por_baixo)
		_:
			# Flutuante: sem giro (a física aplica a flutuação).
			res.velocidade = _golpe(fisica.posicao, destino, vmax * lerpf(0.75, 1.0, q), Vector3.ZERO, q)


## Sem tipo escolhido: no ar = viagem; bola abaixo da cintura = por baixo; senão flutuante.
func _deduzir_tipo_saque(atleta: Atleta, fisica: FisicaBola) -> int:
	if not atleta.no_chao():
		return TipoSaque.Tipo.VIAGEM
	if fisica.posicao.y < atleta.config.altura * FRACAO_ALTURA_SAQUE_POR_BAIXO:
		return TipoSaque.Tipo.POR_BAIXO
	return TipoSaque.Tipo.FLUTUANTE


## Contato bom (qualidade ≥ limite) garante passar a rede; contato ruim pode ir na rede.
func _golpe(origem: Vector3, destino: Vector3, vel: float, giro: Vector3, q: float) -> Vector3:
	if q >= cfg.qualidade_garante_rede:
		return mirar_por_cima_da_rede(cfg_bola, cfg_quadra, origem, destino, vel, giro)
	return FisicaBola.resolver_lancamento(cfg_bola, cfg_quadra, origem, destino, vel, giro)


func _bloqueio(atleta: Atleta, fisica: FisicaBola, q: float, res: Resultado) -> void:
	var v := fisica.velocidade
	var sentido := -float(atleta.lado)  # o bloqueio devolve a bola para o lado adversário
	if _bola_escapa_do_bloqueio(atleta, fisica, q):
		_bola_explorada(atleta, fisica, res)
		return
	if q >= cfg.qualidade_bloqueio_ponto:
		# Mãos fechadas e invadindo: a bola volta para baixo na quadra de quem atacou.
		res.velocidade = Vector3(v.x * 0.3 + rng.randfn(0, 0.8), -absf(v.length()) * 0.25,
			sentido * absf(v.z) * cfg.amortecimento_bloqueio)
	else:
		# Bola espirra no bloqueio: sobe e segue para o lado de quem bloqueou (amortecida).
		res.velocidade = Vector3(v.x * 0.5 + rng.randfn(0, 2.0), 2.0 + absf(v.y) * 0.3 + rng.randf() * 2.0,
			v.z * (0.25 + rng.randf() * 0.3))


## Posição da bola na largura das mãos do bloqueio: 0 = no meio, 1 = na ponta dos dedos de fora.
func borda_maos(atleta: Atleta, pos_bola: Vector3) -> float:
	var lateral := atleta.frente().cross(Vector3.UP)
	var centro := atleta.ponto_contato(Atleta.Acao.BLOQUEIO)
	return clampf(absf((pos_bola - centro).dot(lateral)) / maxf(cfg.meia_largura_maos, 0.01), 0.0, 1.0)


## A bola vinda de um ataque explorado (ou que pegou só a ponta dos dedos) escapa para fora?
func _bola_escapa_do_bloqueio(atleta: Atleta, fisica: FisicaBola, q_bloqueio: float) -> bool:
	if golpe_ultimo_ataque < 0 or fisica.velocidade.z * float(atleta.lado) <= 0.0:
		return false  # só bola de ataque vindo para o lado de quem bloqueia
	var chance := 0.0
	if golpe_ultimo_ataque == OpcoesAtaque.Golpe.EXPLORAR:
		chance = cfg.chance_explorar_base + cfg.chance_explorar_bonus * qualidade_ultimo_ataque \
			- cfg.chance_explorar_reducao * q_bloqueio
	elif borda_maos(atleta, fisica.posicao) >= cfg.borda_mao_escapa:
		chance = cfg.chance_escapa_borda * (1.0 - q_bloqueio * 0.5)
	return rng.randf() < chance


## Bola explorada: espirra na mão de fora e sai pela lateral/fundo do lado de quem bloqueou.
func _bola_explorada(atleta: Atleta, fisica: FisicaBola, res: Resultado) -> void:
	var v := fisica.velocidade
	var centro := atleta.ponto_contato(Atleta.Acao.BLOQUEIO)
	var fora := signf(fisica.posicao.x - centro.x)
	if absf(fisica.posicao.x - centro.x) < 0.05:
		fora = signf(fisica.posicao.x) if absf(fisica.posicao.x) > 0.01 else 1.0
	var horizontal := Vector3(v.x, 0.0, v.z) * cfg.fracao_vel_explorada
	res.velocidade = horizontal + Vector3(fora * cfg.saida_lateral_explorada * rng.randf_range(0.8, 1.3),
		cfg.subida_explorada * rng.randf_range(0.7, 1.4), 0.0)
	res.giro = Vector3(rng.randfn(0, 6.0), rng.randfn(0, 6.0), rng.randfn(0, 6.0))
	res.explorada = true
	golpe_ultimo_ataque = -1


# ---------------- Área de contato do corpo (sem apertar botão) ----------------

## A bola bateu nas mãos levantadas de quem está no ar na rede, ou no tronco de quem está
## parado no caminho de uma bola forte? Preenche 'res' (bloqueio ou "bola no corpo") e devolve true.
## Quem chama decide quem pode (não pode ser quem acabou de tocar).
func tentar_passivo(atleta: Atleta, fisica: FisicaBola, res: Resultado) -> bool:
	res.houve = false
	var p := fisica.posicao
	var v := fisica.velocidade
	if v.z * float(atleta.lado) <= 0.0 and absf(p.z) > 0.05:
		return false  # a bola não vem para o lado deste atleta
	var r := fisica.raio()
	var base := atleta.posicao_fisica()
	if not atleta.no_chao() and absf(base.z) < cfg.dist_rede_bloqueio_passivo and absf(p.z) < 0.6:
		var centro := atleta.ponto_contato(Atleta.Acao.BLOQUEIO)
		var lateral := atleta.frente().cross(Vector3.UP)
		var rel := p - centro
		var lat := rel.dot(lateral)
		if absf(lat) <= cfg.meia_largura_maos + r and rel.y <= r + 0.1 and rel.y >= -cfg.altura_bracos - r \
				and absf(rel.dot(atleta.frente())) <= 0.35 + r:
			var borda := clampf(absf(lat) / cfg.meia_largura_maos, 0.0, 1.0)
			var q := clampf((1.0 - borda * borda) * cfg.qualidade_bloqueio_passivo * lerpf(0.55, 1.0, atleta.config.tecnica), 0.05, 1.0)
			_preparar_res(res, Atleta.Acao.BLOQUEIO, q)
			res.e_bloqueio = true
			_bloqueio(atleta, fisica, q, res)
			return true
		return false
	if not atleta.no_chao() or v.length() < cfg.vel_min_bola_corpo:
		return false
	var altura := atleta.config.altura
	if p.y < altura * 0.45 or p.y > altura * 0.9:
		return false
	var d := Vector2(p.x - base.x, p.z - base.z).length()
	if d > cfg.raio_tronco + r:
		return false
	_preparar_res(res, Atleta.Acao.MANCHETE, 0.15)
	var normal := Vector3(p.x - base.x, 0.0, p.z - base.z).normalized()
	if normal == Vector3.ZERO:
		normal = Vector3(0, 0, -float(atleta.lado))
	var refletida := v - 2.0 * v.dot(normal) * normal
	res.velocidade = refletida * cfg.amortecimento_corpo + Vector3(rng.randfn(0, 1.0), cfg.subida_corpo, 0.0)
	golpe_ultimo_ataque = -1
	return true


func _preparar_res(res: Resultado, a: Atleta.Acao, q: float) -> void:
	res.houve = true
	res.acao = a
	res.qualidade = q
	res.giro = Vector3.ZERO
	res.duracao = 0.0
	res.e_bloqueio = false
	res.semente = 0
	res.tipo_saque = -1
	res.fator_flutuacao = 1.0
	res.forca = 1.0
	res.finta = false
	res.efeito = 0
	res.golpe = 0
	res.explorada = false
	res.passivo = true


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


# ================= Saque do jogador (tipos, força, mira) =================
#
# Fluxo em dois passos (jogo):
#   1. soltou a carga  -> iniciar_saque_humano(atleta, fisica, tipo): lança a bola.
#   2. bola descendo na altura_contato(tipo, atleta) -> bater_saque_humano(...).
#   Viagem: segurar o salto a partir de inicio_carga_salto() e soltar em atraso_salto().
# Ou tudo de uma vez: saque_humano(...).

## Saque completo numa chamada (sem esperar o lançamento): põe a bola no ponto ideal
## de contato e bate. Útil para testes e atalhos.
func saque_humano(atleta: Atleta, fisica: FisicaBola, tipo: int, alvo: Vector3, forca: float, res: Resultado) -> void:
	fisica.lancar(ponto_contato_saque(tipo, atleta), Vector3.ZERO, Vector3.ZERO, rng.randi())
	_finalizar_saque_humano(atleta, fisica, tipo, alvo, forca, _fator_tecnica(atleta), res)


## Passo 1: lança a bola do jeito certo para o tipo (da mão, até o ponto de contato).
func iniciar_saque_humano(atleta: Atleta, fisica: FisicaBola, tipo: int) -> void:
	var l := lancamento_saque(tipo, atleta)
	fisica.lancar(l[0], l[1], Vector3.ZERO, rng.randi())
	tipo_saque_atual = tipo


## Passo 2: bate na bola onde ela estiver. A qualidade cai com a distância entre a bola e a
## mão agora (no ar, se o atleta saltou); mesmo longe a bola sai da mão.
## Preenche 'res' (lance a bola com res.velocidade, res.giro e res.semente) e já lança 'fisica'.
func bater_saque_humano(atleta: Atleta, fisica: FisicaBola, tipo: int, alvo: Vector3, forca: float, res: Resultado) -> void:
	var t := TipoSaque.dados(tipo)
	var d := fisica.posicao.distance_to(mao_no_saque(tipo, atleta))
	var posicao := maxf(1.0 - (d / t.raio_tolerancia) * (d / t.raio_tolerancia), t.qualidade_minima)
	_finalizar_saque_humano(atleta, fisica, tipo, alvo, forca, posicao * _fator_tecnica(atleta), res)


func _finalizar_saque_humano(atleta: Atleta, fisica: FisicaBola, tipo: int, alvo: Vector3, forca: float,
		q: float, res: Resultado) -> void:
	_bater_saque(fisica.posicao, alvo, tipo, forca, q, res)
	res.houve = true
	res.acao = Atleta.Acao.SAQUE_BATER
	res.duracao = 0.0
	res.e_bloqueio = false
	fisica.lancar(fisica.posicao, res.velocidade, res.giro, res.semente, res.fator_flutuacao)
	atleta.encerrar_acao()
	tipo_saque_atual = -1


func _fator_tecnica(atleta: Atleta) -> float:
	return lerpf(FATOR_TECNICA_MIN, 1.0, atleta.config.tecnica)


## Núcleo do saque (jogador e bots): mira com erro e preenche 'res'.
func _bater_saque(origem: Vector3, alvo: Vector3, tipo: int, forca: float, q: float, res: Resultado) -> void:
	var t := TipoSaque.dados(tipo)
	var fora := t.fora_da_zona(forca)
	var erro_alvo := t.erro_alvo + (1.0 - q) * t.erro_alvo_contato_ruim + fora * t.erro_alvo_fora_zona
	var mirado := alvo + Vector3(rng.randfn(0.0, erro_alvo), 0.0, rng.randfn(0.0, erro_alvo))
	mirado.y = cfg_bola.raio()
	var v := velocidade_saque_ideal(cfg_bola, cfg_quadra, origem, mirado, tipo, forca)
	res.fator_flutuacao = t.fator_flutuacao
	# Erro do ângulo de saída (sobe/desce): é o que manda na rede ou para fora.
	var erro_angulo := deg_to_rad((1.0 - q) * t.erro_elevacao + fora * t.erro_elevacao_fora_zona)
	var eixo := Vector3.UP.cross(Vector3(v.x, 0.0, v.z))
	if eixo.length_squared() > FisicaBola.EPSILON:
		v = v.rotated(eixo.normalized(), rng.randfn(0.0, erro_angulo))
	v *= 1.0 + rng.randfn(0.0, t.ruido_velocidade * (1.0 - q + fora))
	res.velocidade = v
	res.giro = giro_saque(origem, mirado, tipo)
	res.qualidade = q
	res.tipo_saque = tipo
	res.semente = rng.randi()
	if res.semente == SEMENTE_MIRA_SAQUE:
		res.semente += 1


## Velocidade de saída sem erro nenhum. Dentro da zona ideal a bola cai no alvo (passando
## a rede; se faltar alcance, o atleta bate mais forte). Fora da zona a direção é a da
## borda da zona, mas a velocidade é a da força escolhida: fraca = curta/rede, forte = longa.
static func velocidade_saque_ideal(cb: ConfigBola, cq: ConfigQuadra, origem: Vector3, alvo: Vector3,
		tipo: int, forca: float) -> Vector3:
	var t := TipoSaque.dados(tipo)
	var destino := alvo
	destino.y = cb.raio()
	var f_ref := clampf(forca, t.zona_ideal.x, t.zona_ideal.y)
	var giro := giro_saque(origem, destino, tipo)
	var v := _mirar_saque(cb, cq, origem, destino, t.velocidade(f_ref), giro, t)
	return v * (t.velocidade(forca) / t.velocidade(f_ref))


## Mira do saque: passa a rede com folga (se não der, bate mais fraco, o que levanta a
## trajetória) e alcança o alvo (se cair curto, bate mais forte até o limite do tipo).
## Alvo curto demais para qualquer batida tensa: parábola mais alta (como uma "bola de segurança").
## A mira ignora a flutuação (a bola real oscila em volta do ponto mirado).
static func _mirar_saque(cb: ConfigBola, cq: ConfigQuadra, origem: Vector3, destino: Vector3,
		vel: float, giro: Vector3, t: TipoSaque) -> Vector3:
	var sim := FisicaBola.new(cb, cq)
	var limite := t.vel_max * LIMITE_COMPENSACAO_SAQUE
	var exigida := cq.altura_rede + t.folga_rede
	var pode_aumentar := true
	var elevacao := NAN
	# Contato mais baixo que a rede (por baixo): só passa em parábola alta.
	if origem.y < cq.altura_rede:
		return _lob_saque(sim, cb, cq, origem, destino, giro, exigida)
	for _i in TENTATIVAS_MIRA_SAQUE:
		var r := _direcao_saque(sim, cb, cq, origem, destino, vel, giro, elevacao)
		var v: Vector3 = r[0]
		elevacao = asin(clampf(v.y / vel, -1.0, 1.0))
		if r[1] < exigida or (r[3] > TOLERANCIA_LOB_SAQUE and r[2] <= 0.0):
			# Sem folga na rede, ou passou do alvo mesmo na elevação mais baixa: bate mais fraco.
			pode_aumentar = false
			vel *= REDUCAO_FOLGA_SAQUE
		elif r[2] > TOLERANCIA_ALCANCE_SAQUE and pode_aumentar and vel < limite:
			vel = minf(vel * AUMENTO_ALCANCE_SAQUE, limite)
		else:
			return v
	return _lob_saque(sim, cb, cq, origem, destino, giro, exigida)


## Bola de segurança: parábola alta (ramo alto da elevação) com ápice acima da rede, subindo
## o ápice até passar com folga. Usa a mesma busca rápida da direção.
static func _lob_saque(sim: FisicaBola, cb: ConfigBola, cq: ConfigQuadra, origem: Vector3,
		destino: Vector3, giro: Vector3, exigida: float) -> Vector3:
	var apice := maxf(exigida, origem.y) + ALTURA_EXTRA_SAQUE_SEGURO
	var distancia := Vector2(destino.x - origem.x, destino.z - origem.z).length()
	var melhor := Vector3.ZERO
	var melhor_erro := INF
	for _i in TENTATIVAS_MIRA_SAQUE:
		# Chute sem ar: velocidade vertical pelo ápice, horizontal pelo tempo de voo.
		var vy := sqrt(2.0 * cb.gravidade * (apice - origem.y))
		var tempo := vy / cb.gravidade + sqrt(2.0 * maxf(apice - destino.y, FisicaBola.EPSILON) / cb.gravidade)
		var vh := distancia / tempo
		var vel := Vector2(vy, vh).length()
		var r := _direcao_saque(sim, cb, cq, origem, destino, vel, giro, atan2(vy, vh), true)
		# O ar encurta a parábola: se faltou alcance, lança mais rápido (mesma busca).
		for _j in TENTATIVAS_ALCANCE_LOB:
			if r[2] <= TOLERANCIA_DIRECAO_SAQUE:
				break
			vel *= 1.0 + r[2] / distancia
			r = _direcao_saque(sim, cb, cq, origem, destino, vel, giro, asin(clampf(r[0].y / r[0].length(), -1.0, 1.0)), true)
		# Quem não passa a rede com folga só vale se nada melhor aparecer (erro de alcance somado).
		var erro: float = r[3] + (0.0 if r[1] >= exigida else PENALIDADE_REDE_LOB)
		if erro < melhor_erro:
			melhor_erro = erro
			melhor = r[0]
		if erro < TOLERANCIA_LOB_SAQUE:
			break
		apice += ALTURA_EXTRA_SAQUE_SEGURO
	return melhor


## Direção (velocidade com módulo 'vel') que faz a bola cair no destino: busca da elevação
## pela secante e correção do azimute, poucas simulações de passo grosso (sem colisões).
## Devolve [velocidade, altura ao cruzar a rede (-1 se não passou entre as antenas],
## quanto faltou de alcance (m, 0 se chegou), erro de alcance da última simulação (m)]. 'elevacao_inicial' (NAN = chute no vácuo);
## 'ramo_alto' = parábola alta (a elevação maior alcança menos).
static func _direcao_saque(sim: FisicaBola, cb: ConfigBola, cq: ConfigQuadra, origem: Vector3,
		destino: Vector3, vel: float, giro: Vector3, elevacao_inicial: float, ramo_alto := false) -> Array:
	var plano := Vector2(destino.x - origem.x, destino.z - origem.z)
	var distancia := plano.length()
	var az_alvo := atan2(plano.x, plano.y)
	var az := az_alvo
	var el := elevacao_inicial
	if is_nan(el):
		el = _elevacao_no_vacuo(cb.gravidade, vel, distancia, destino.y - origem.y)
	var el_min := deg_to_rad(cb.elevacao_min_graus)
	var el_max := deg_to_rad(cb.elevacao_max_graus)
	var passo_max := deg_to_rad(PASSO_MAX_ELEVACAO_GRAUS)
	var el_ant := NAN
	var f_ant := 0.0
	var altura := -1.0
	var falta := 0.0
	var erro := 0.0
	for _i in ITERACOES_DIRECAO_SAQUE:
		var p := _voar_mira(sim, cb, cq, origem, FisicaBola._direcao(az, el) * vel, giro, destino.y)
		altura = p.z
		var alcance := Vector2(p.x - origem.x, p.y - origem.z).length()
		var f := alcance - distancia
		var erro_az := angle_difference(atan2(p.x - origem.x, p.y - origem.z), az_alvo)
		falta = maxf(-f, 0.0)
		erro = absf(f)
		if absf(f) < TOLERANCIA_DIRECAO_SAQUE and absf(erro_az) * distancia < TOLERANCIA_DIRECAO_SAQUE:
			falta = 0.0
			break
		az += erro_az
		var passo := deg_to_rad(PASSO_INICIAL_ELEVACAO_GRAUS) * (-signf(f)) * (-1.0 if ramo_alto else 1.0)
		if not is_nan(el_ant) and absf(el - el_ant) > 0.00001 and absf((f - f_ant) / (el - el_ant)) > 0.01:
			passo = -f * (el - el_ant) / (f - f_ant)
		el_ant = el
		f_ant = f
		el = clampf(el + clampf(passo, -passo_max, passo_max), el_min, el_max)
	return [FisicaBola._direcao(az, el) * vel, altura, falta, erro]


## Elevação (rad) da trajetória mais baixa sem ar que cobre a distância e a diferença de altura.
static func _elevacao_no_vacuo(g: float, vel: float, distancia: float, dh: float) -> float:
	var disc := vel * vel * vel * vel - g * (g * distancia * distancia + 2.0 * dh * vel * vel)
	if disc <= 0.0 or distancia < FisicaBola.EPSILON:
		return PI * 0.25
	return atan((vel * vel - sqrt(disc)) / (g * distancia))


## Voa a bola sem colisões (passo grosso, sem flutuação) até o centro descer por y_alvo.
## Devolve (x, z de chegada, altura ao cruzar a rede entre as antenas ou -1).
static func _voar_mira(sim: FisicaBola, cb: ConfigBola, cq: ConfigQuadra, origem: Vector3,
		v: Vector3, giro: Vector3, y_alvo: float) -> Vector3:
	sim.lancar(origem, v, giro, SEMENTE_MIRA_SAQUE, 0.0)
	var dt := cb.dt_fisica * MULT_PASSO_MIRA_SAQUE
	var lado := signf(origem.z)
	var altura := -1.0
	var meia := cq.meia_largura()
	while sim.tempo < cb.tempo_max_voo:
		var ant := sim.posicao
		sim._integrar(dt)
		var p := sim.posicao
		if altura < 0.0 and ant.z * lado > 0.0 and p.z * lado <= 0.0:
			var f := ant.z / (ant.z - p.z)
			if absf(lerpf(ant.x, p.x, f)) <= meia:
				altura = lerpf(ant.y, p.y, f)
		if sim.velocidade.y < 0.0 and p.y <= y_alvo and ant.y > y_alvo:
			var f2 := (ant.y - y_alvo) / (ant.y - p.y)
			return Vector3(lerpf(ant.x, p.x, f2), lerpf(ant.z, p.z, f2), altura)
	return Vector3(sim.posicao.x, sim.posicao.z, altura)


static func giro_saque(origem: Vector3, alvo: Vector3, tipo: int) -> Vector3:
	var rps := TipoSaque.dados(tipo).giro_rps
	if rps <= 0.0:
		return Vector3.ZERO
	return _giro_para_frente(origem, alvo, rps)


## Lançamento do tipo: [ponto onde a bola sai da mão, velocidade]. A bola sobe até
## altura_lancamento acima do contato e desce passando pelo ponto de contato.
func lancamento_saque(tipo: int, atleta: Atleta) -> Array:
	var t := TipoSaque.dados(tipo)
	var base := atleta.posicao_fisica()
	base.y = 0.0
	var mao := base + atleta.frente() * t.frente_soltura + Vector3(0, atleta.config.altura * t.fracao_altura_soltura, 0)
	var contato := ponto_contato_saque(tipo, atleta)
	var vel := FisicaBola.resolver_por_altura(cfg_bola, cfg_quadra, mao, contato, contato.y + t.altura_lancamento)
	return [mao, vel]


## Altura (m, do chão) do contato ideal: cintura (por baixo), braço estendido (flutuante)
## ou braço estendido no alto do salto com carga total, parado (viagem).
static func altura_contato(tipo: int, atleta: Atleta) -> float:
	var t := TipoSaque.dados(tipo)
	if not t.contato_acima_da_cabeca:
		return atleta.config.altura * t.fracao_altura_contato
	return atleta.config.alcance_em_pe() - t.recuo_alcance + altura_salto(tipo, atleta)


## Impulsão (m) que o atleta precisa no saque (0 = em pé): salto parado com carga total.
static func altura_salto(tipo: int, atleta: Atleta) -> float:
	return atleta.calcular_impulso(1.0, 0.0) * TipoSaque.dados(tipo).fracao_impulsao


## Ponto ideal de contato no mundo, planejado a partir da posição (no chão) do atleta agora.
static func ponto_contato_saque(tipo: int, atleta: Atleta) -> Vector3:
	var base := atleta.posicao_fisica()
	base.y = 0.0
	return base + _deslocamento_mao(tipo, atleta) + Vector3(0, altura_contato(tipo, atleta), 0)


## Onde a mão que bate está AGORA (segue o atleta no ar). Compare com a bola.
static func mao_no_saque(tipo: int, atleta: Atleta) -> Vector3:
	var p := atleta.posicao_fisica()
	var em_pe := altura_contato(tipo, atleta) - altura_salto(tipo, atleta)
	return p + _deslocamento_mao(tipo, atleta) + Vector3(0, em_pe, 0)


static func _deslocamento_mao(tipo: int, atleta: Atleta) -> Vector3:
	var t := TipoSaque.dados(tipo)
	var f := atleta.frente()
	var lado := f.cross(Vector3.UP) * (t.lateral_mao if atleta.config.destro else -t.lateral_mao)
	return f * t.frente_contato + lado


## Tempo (s) do lançamento até a bola descer na altura de contato (física de verdade).
func tempo_ate_contato(tipo: int, atleta: Atleta) -> float:
	var l := lancamento_saque(tipo, atleta)
	var y := altura_contato(tipo, atleta)
	var sim := FisicaBola.new(cfg_bola, cfg_quadra)
	sim.lancar(l[0], l[1])
	var t := 0.0
	while t < TEMPO_MAX_LANCAMENTO:
		sim.passo(cfg_bola.dt_fisica)
		t += cfg_bola.dt_fisica
		if sim.velocidade.y < 0.0 and sim.posicao.y <= y:
			return t
	return t


## Viagem: quando (s depois do lançamento) soltar o salto para estar no alto na hora do
## contato. -1 se o tipo é em pé.
func atraso_salto(tipo: int, atleta: Atleta) -> float:
	var h := altura_salto(tipo, atleta)
	if h <= 0.0:
		return -1.0
	return tempo_ate_contato(tipo, atleta) - sqrt(2.0 * h / Atleta.GRAVIDADE)


## Quando começar a segurar o salto (carga total leva config.tempo_carga_max). -1 se em pé.
func inicio_carga_salto(tipo: int, atleta: Atleta) -> float:
	var a := atraso_salto(tipo, atleta)
	if a < 0.0:
		return -1.0
	return maxf(a - atleta.config.tempo_carga_max, 0.0)


# ---------------- Ajudas para a interface ----------------

static func nome(tipo: int) -> String:
	return TipoSaque.nome_de(tipo)


static func descricao(tipo: int) -> String:
	return TipoSaque.descricao_de(tipo)


static func zona_ideal(tipo: int) -> Vector2:
	return TipoSaque.zona_ideal_de(tipo)


static func velocidade_kmh(tipo: int, forca: float) -> float:
	return TipoSaque.velocidade_kmh(tipo, forca)


## Pontos da trajetória esperada (sem erro e sem flutuação) para desenhar a prévia.
## O primeiro ponto é a origem; o último é onde a bola toca o chão. É caro (resolve a
## mira): recalcule só quando alvo/força/tipo mudarem de verdade.
static func prever_trajetoria(cb: ConfigBola, cq: ConfigQuadra, origem: Vector3, alvo: Vector3,
		tipo: int, forca: float) -> PackedVector3Array:
	var destino := alvo
	destino.y = cb.raio()
	var v := velocidade_saque_ideal(cb, cq, origem, destino, tipo, forca)
	var sim := FisicaBola.new(cb, cq)
	sim.lancar(origem, v, giro_saque(origem, destino, tipo), SEMENTE_MIRA_SAQUE, 0.0)
	var pontos := PackedVector3Array([origem])
	var t := 0.0
	var dt := cb.dt_fisica * MULT_PASSO_PREVIA # um ponto por passo grosso
	while t < TEMPO_MAX_PREVIA:
		sim.passo(dt)
		t += dt
		if sim.teve_evento(FisicaBola.Evento.TOCOU_CHAO):
			pontos.append(sim.ponto_chao)
			break
		pontos.append(sim.posicao)
	return pontos
