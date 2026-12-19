## Atleta (jogador humano ou bot): deslocamento humano, salto com carga e
## passada, peixinho e as janelas de ação (manchete, toque, ataque, bloqueio, saque).
## Não usa o motor de física: integra a própria posição no passo fixo (120 Hz).
## Quem decide a entrada é o controle do jogador ou o cérebro do bot.
class_name Atleta
extends Node3D

signal saltou(impulso: float)
signal aterrissou
signal acao_iniciada(acao: Acao)

const GRAVIDADE := 9.81

enum Estado { CHAO, CARREGANDO, AR, PEIXINHO, CAIDO }
enum Acao { NENHUMA, MANCHETE, TOQUE, ATAQUE, BLOQUEIO, SAQUE_LANCAR, SAQUE_BATER, PEIXINHO }

## Duração da janela de cada ação (s): o contato só acontece dentro dela.
const DURACAO_ACAO := {
	Acao.MANCHETE: 0.55, Acao.TOQUE: 0.35, Acao.ATAQUE: 0.22, Acao.BLOQUEIO: 0.9,
	Acao.SAQUE_LANCAR: 0.4, Acao.SAQUE_BATER: 0.2, Acao.PEIXINHO: 0.7,
}

@export var config: ConfigAtleta
## Alcance extra do braço na cortada (m). Só o jogador humano usa (vem de ConfigControles).
var alcance_extra_ataque := 0.0
var alcance_extra_toque := 0.0
var alcance_extra_manchete := 0.0
var alcance_extra_bloqueio := 0.0
## A batida (cortada/toque) acontece este tanto (m) mais à frente do corpo. Só o humano usa.
var avanco_ataque := 0.0
var avanco_toque := 0.0
## Perfil (atributos e humor) e cansaço (0–1). Sem `perfis` o atleta não cansa (testes).
var perfil: PerfilAtleta
var perfis: ConfigPerfis
var cansaco := 0.0
## Valores do ConfigAtleta sem cansaço (o cansaço reduz a partir deles).
var _base_cansaco := {}
## Campo do ConfigAtleta -> qual perda do cansaço vale para ele.
const CAMPOS_CANSACO := {"vel_max_frente": &"vel", "vel_max_lateral": &"vel", "vel_max_tras": &"vel",
	"aceleracao": &"vel", "vel_peixinho": &"vel", "impulsao": &"salto", "ataque_kmh_max": &"forca",
	"saque_kmh_max": &"forca"}
## Lado da quadra: 1 = z>0 (time do jogador), -1 = z<0.
@export var lado := 1
@export var id_jogador := 0

# ---- Entrada (preenchida a cada quadro pelo controle/cérebro) ----
## Direção desejada no mundo (XZ), comprimento 0–1.
var direcao_desejada := Vector3.ZERO
## Para onde o corpo está virado (graus, 0 = olhando para -Z).
var yaw := 0.0
var segurando_salto := false

# ---- Estado ----
var estado := Estado.CHAO
var velocidade := Vector3.ZERO
var acao := Acao.NENHUMA
var tempo_acao := 0.0
## Fração 0–1 da carga do salto atual.
var carga := 0.0
## Impulsão do último salto (m) e se foi salto de ataque (com passada).
var impulso_salto := 0.0
var salto_com_passada := false
var pose := Pose.new()

var _pos_anterior := Vector3.ZERO
var _pos_atual := Vector3.ZERO
var _tempo_estado := 0.0
var _segurava := false
## Velocidade horizontal no começo da carga do salto: a passada conta por ela
## (durante a carga o atleta freia, mas o embalo da corrida continua valendo).
var _rapidez_inicio_carga := 0.0
var _limites := AABB(Vector3(-8, 0, -14), Vector3(16, 10, 28))


func _ready() -> void:
	_pos_atual = position
	_pos_anterior = position
	pose.destro = config.destro


func teleportar(p: Vector3) -> void:
	_pos_atual = p
	_pos_anterior = p
	position = p
	velocidade = Vector3.ZERO
	estado = Estado.CHAO


## Desloca o atleta na horizontal sem mexer na velocidade (ímã de posição do jogador).
func empurrar(deslocamento: Vector3) -> void:
	_pos_atual.x = clampf(_pos_atual.x + deslocamento.x, _limites.position.x, _limites.end.x)
	_pos_atual.z = clampf(_pos_atual.z + deslocamento.z, _limites.position.z, _limites.end.z)


## Área em que o atleta pode andar (em coordenadas do mundo).
func definir_limites(caixa: AABB) -> void:
	_limites = caixa


# ---------------- Cansaço ----------------

## Liga o cansaço: guarda os valores "descansados" do corpo (chamar depois de aplicar o perfil).
func preparar_cansaco(cfg: ConfigPerfis) -> void:
	perfis = cfg
	_base_cansaco.clear()
	for k in CAMPOS_CANSACO:
		_base_cansaco[k] = config.get(k)
	cansaco = 0.0


## Desgaste de um passo com a bola em jogo: o tempo de rally cansa, correr cansa mais.
func desgastar(dt: float) -> void:
	if perfis == null:
		return
	var rapidez := Vector2(velocidade.x, velocidade.z).length() / maxf(_base_cansaco["vel_max_frente"], 0.1)
	_somar_cansaco((perfis.cansaco_por_s + perfis.cansaco_corrida_por_s * rapidez) * dt)


## Descanso entre rallies/sets: tira esta fração do cansaço.
func recuperar(fracao: float) -> void:
	if perfis == null:
		return
	cansaco *= 1.0 - clampf(fracao, 0.0, 1.0)
	_aplicar_cansaco()


func _somar_cansaco(base: float) -> void:
	if perfis == null:
		return
	var f := perfil.fator_desgaste(perfis) if perfil != null else 1.0
	cansaco = clampf(cansaco + base * f, 0.0, 1.0)
	_aplicar_cansaco()


## Corpo cansado: menos velocidade, salto e força (proporcional ao cansaço).
func _aplicar_cansaco() -> void:
	for k in _base_cansaco:
		var perda := perfis.perda_velocidade
		match CAMPOS_CANSACO[k]:
			&"salto": perda = perfis.perda_salto
			&"forca": perda = perfis.perda_forca
		config.set(k, _base_cansaco[k] * (1.0 - perda * cansaco))


func posicao_fisica() -> Vector3:
	return _pos_atual


func no_chao() -> bool:
	return estado == Estado.CHAO or estado == Estado.CARREGANDO


## Começa uma ação (abre a janela de contato). Devolve false se não puder agora.
func iniciar_acao(nova: Acao) -> bool:
	if estado == Estado.CAIDO:
		return false
	if nova == Acao.PEIXINHO:
		return _iniciar_peixinho()
	acao = nova
	tempo_acao = DURACAO_ACAO.get(nova, 0.3)
	acao_iniciada.emit(nova)
	return true


func encerrar_acao() -> void:
	acao = Acao.NENHUMA
	tempo_acao = 0.0


func _physics_process(dt: float) -> void:
	passo(dt)


## Um passo fixo de simulação (também chamado direto nos testes).
func passo(dt: float) -> void:
	_pos_anterior = _pos_atual
	_tempo_estado += dt
	_atualizar_salto(dt)
	match estado:
		Estado.CHAO, Estado.CARREGANDO:
			_mover_no_chao(dt)
		Estado.AR, Estado.PEIXINHO:
			velocidade.y -= GRAVIDADE * dt
		Estado.CAIDO:
			velocidade = velocidade.move_toward(Vector3.ZERO, config.frenagem * dt)
			if _tempo_estado >= config.tempo_levantar:
				_mudar_estado(Estado.CHAO)
	_pos_atual += velocidade * dt
	_pos_atual.x = clampf(_pos_atual.x, _limites.position.x, _limites.end.x)
	_pos_atual.z = clampf(_pos_atual.z, _limites.position.z, _limites.end.z)
	_checar_chao()
	if tempo_acao > 0.0:
		tempo_acao -= dt
		if tempo_acao <= 0.0:
			encerrar_acao()


func _process(dt: float) -> void:
	var f := Engine.get_physics_interpolation_fraction()
	position = _pos_anterior.lerp(_pos_atual, f)
	_atualizar_pose(dt)


# ---------------- Deslocamento ----------------

## Velocidade máxima depende da direção em relação ao corpo (frente > lado > trás),
## numa elipse, para não haver "degraus" ao girar o joystick.
func _vel_max_na_direcao(dir_mundo: Vector3) -> float:
	var local := dir_mundo.rotated(Vector3.UP, -deg_to_rad(yaw))
	var frente := config.vel_max_frente if local.z < 0.0 else config.vel_max_tras
	var a := local.x * frente
	var b := local.z * config.vel_max_lateral
	var n := Vector2(local.x, local.z).length()
	if n < 0.0001:
		return 0.0
	# Raio da elipse com semi-eixos (lateral, frente/trás) na direção pedida.
	return (frente * config.vel_max_lateral) / sqrt(b * b + a * a) * n


func _mover_no_chao(dt: float) -> void:
	var d := direcao_desejada
	d.y = 0.0
	d = d.limit_length(1.0)
	var alvo := Vector3.ZERO
	if d.length() > 0.001:
		alvo = d.normalized() * _vel_max_na_direcao(d.normalized()) * d.length()
	if estado == Estado.CARREGANDO:
		alvo *= config.fator_vel_carregando
	var atual := Vector3(velocidade.x, 0.0, velocidade.z)
	# Mudar de direção usa a frenagem (mais forte); só ganhar velocidade usa a aceleração.
	var acelerando := alvo.length() > atual.length() and alvo.dot(atual) >= 0.0
	var taxa := config.aceleracao if acelerando else config.frenagem
	atual = atual.move_toward(alvo, taxa * dt)
	velocidade.x = atual.x
	velocidade.z = atual.z


# ---------------- Salto ----------------

func _atualizar_salto(dt: float) -> void:
	var apertou := segurando_salto and not _segurava
	var soltou := not segurando_salto and _segurava
	_segurava = segurando_salto
	if apertou and estado == Estado.CHAO:
		_mudar_estado(Estado.CARREGANDO)
		carga = 0.0
		_rapidez_inicio_carga = Vector2(velocidade.x, velocidade.z).length()
	if estado == Estado.CARREGANDO:
		carga = minf(carga + dt / config.tempo_carga_max, 1.0)
		if soltou:
			_saltar()


## Impulsão = impulsão máxima × carga (com mínimo) × bônus da passada.
func calcular_impulso(carga_salto: float, rapidez_horizontal: float) -> float:
	var fator_carga := lerpf(config.carga_minima, 1.0, carga_salto)
	var fator_passada := 1.0 + config.bonus_passada * clampf(rapidez_horizontal / config.vel_max_frente, 0.0, 1.0)
	return config.impulsao * fator_carga * fator_passada


func _saltar() -> void:
	var rapidez := maxf(Vector2(velocidade.x, velocidade.z).length(), _rapidez_inicio_carga)
	impulso_salto = calcular_impulso(carga, rapidez)
	salto_com_passada = rapidez > config.vel_max_frente * 0.35
	velocidade.x *= config.conserva_horizontal_salto
	velocidade.z *= config.conserva_horizontal_salto
	velocidade.y = sqrt(2.0 * GRAVIDADE * impulso_salto)
	_mudar_estado(Estado.AR)
	if perfis != null:
		_somar_cansaco(perfis.cansaco_por_salto)
	saltou.emit(impulso_salto)


## Salta já, sem carregar (bloqueio assistido do jogador). Devolve false se não está no chão.
func _iniciar_peixinho() -> bool:
	if not no_chao():
		return false
	var dir := direcao_desejada
	dir.y = 0.0
	if dir.length() < 0.2:
		dir = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(yaw))
	dir = dir.normalized()
	velocidade = dir * config.vel_peixinho + Vector3(0, config.subida_peixinho, 0)
	yaw = rad_to_deg(atan2(-dir.x, -dir.z))
	acao = Acao.PEIXINHO
	tempo_acao = DURACAO_ACAO[Acao.PEIXINHO]
	_mudar_estado(Estado.PEIXINHO)
	if perfis != null:
		_somar_cansaco(perfis.cansaco_por_mergulho)
	acao_iniciada.emit(Acao.PEIXINHO)
	return true


func _checar_chao() -> void:
	if _pos_atual.y > 0.0:
		return
	_pos_atual.y = 0.0
	if estado == Estado.AR:
		velocidade.y = 0.0
		_mudar_estado(Estado.CHAO)
		aterrissou.emit()
	elif estado == Estado.PEIXINHO:
		velocidade.y = 0.0
		_mudar_estado(Estado.CAIDO)
		aterrissou.emit()
	else:
		velocidade.y = 0.0


func _mudar_estado(novo: Estado) -> void:
	estado = novo
	_tempo_estado = 0.0


# ---------------- Zonas de contato ----------------

## Altura (m) que a mão alcança agora: em pé ou no ar.
func alcance_atual() -> float:
	return config.alcance_em_pe() + _pos_atual.y


func frente() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(yaw))


## Ponto ideal (mundo) onde a bola deve estar para cada tipo de contato.
func ponto_contato(a: Acao) -> Vector3:
	var h := config.altura
	var f := frente()
	var base := _pos_atual
	match a:
		Acao.MANCHETE:
			return base + f * 0.45 + Vector3(0, h * 0.42, 0)
		Acao.TOQUE:
			return base + f * (0.25 + avanco_toque) + Vector3(0, h * 1.06, 0)
		Acao.ATAQUE, Acao.SAQUE_BATER:
			var lado_mao := f.cross(Vector3.UP) * (0.18 if config.destro else -0.18)
			return base + f * (0.30 + (avanco_ataque if a == Acao.ATAQUE else 0.0)) + lado_mao + Vector3(0, config.alcance_em_pe() - 0.12, 0)
		Acao.BLOQUEIO:
			return base + f * 0.25 + Vector3(0, config.alcance_em_pe(), 0)
		Acao.PEIXINHO:
			return base + f * (0.45 + config.alcance_extra_peixinho) + Vector3(0, 0.25, 0)
	return base + Vector3(0, h * 0.6, 0)


## Raio da zona de contato (m): quanto maior, mais fácil; a qualidade cai na borda.
func raio_contato(a: Acao) -> float:
	match a:
		Acao.MANCHETE: return 0.62 + alcance_extra_manchete
		Acao.TOQUE: return 0.45 + alcance_extra_toque
		Acao.ATAQUE: return 0.42 + alcance_extra_ataque
		Acao.SAQUE_BATER: return 0.42
		Acao.BLOQUEIO: return 0.55 + alcance_extra_bloqueio
		Acao.PEIXINHO: return 0.65
	return 0.4


# ---------------- Pose para o visual ----------------

func _atualizar_pose(_dt: float) -> void:
	pose.velocidade = velocidade
	pose.progresso = 0.0
	match estado:
		Estado.CARREGANDO:
			pose.estado = Pose.Estado.CARREGANDO_SALTO
			pose.progresso = carga
		Estado.PEIXINHO:
			pose.estado = Pose.Estado.PEIXINHO
			pose.progresso = clampf(_tempo_estado / 0.5, 0.0, 1.0)
		Estado.CAIDO:
			pose.estado = Pose.Estado.CAIDO
			pose.progresso = clampf(_tempo_estado / config.tempo_levantar, 0.0, 1.0)
		Estado.AR:
			pose.estado = _pose_no_ar()
		_:
			pose.estado = _pose_no_chao()
	if acao != Acao.NENHUMA and pose.estado != Pose.Estado.PEIXINHO:
		pose.progresso = 1.0 - tempo_acao / DURACAO_ACAO.get(acao, 0.3)


func _pose_no_ar() -> Pose.Estado:
	match acao:
		Acao.ATAQUE: return Pose.Estado.BATIDA
		Acao.TOQUE: return Pose.Estado.TOQUE
		Acao.BLOQUEIO: return Pose.Estado.SALTO_BLOQUEIO
		Acao.SAQUE_BATER: return Pose.Estado.SAQUE_BATIDA
	if salto_com_passada:
		return Pose.Estado.SALTO_ATAQUE
	return Pose.Estado.SALTO_BLOQUEIO if _perto_da_rede() else Pose.Estado.SALTO_ATAQUE


func _pose_no_chao() -> Pose.Estado:
	match acao:
		Acao.MANCHETE: return Pose.Estado.MANCHETE
		Acao.TOQUE: return Pose.Estado.TOQUE
		Acao.SAQUE_LANCAR: return Pose.Estado.SAQUE_LANCAMENTO
		Acao.SAQUE_BATER: return Pose.Estado.SAQUE_BATIDA
	var rapidez := Vector2(velocidade.x, velocidade.z).length()
	if rapidez < 0.4:
		return Pose.Estado.PRONTO
	var local := velocidade.rotated(Vector3.UP, -deg_to_rad(yaw))
	if rapidez > config.vel_max_frente * 0.55 and local.z < 0.0:
		return Pose.Estado.CORRENDO
	return Pose.Estado.DESLOCAMENTO


func _perto_da_rede() -> bool:
	return absf(_pos_atual.z) < 1.2
