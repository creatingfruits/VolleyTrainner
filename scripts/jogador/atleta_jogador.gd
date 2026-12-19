## O atleta do jogador, em primeira pessoa. Herda o deslocamento, o salto e as
## ações de Atleta; aqui ficam só a câmera (olhos), o olhar pelo dedo e a mira.
class_name AtletaJogador
extends Atleta

## Limites de giro vertical da cabeça (graus).
const PITCH_MIN := -80.0
const PITCH_MAX := 80.0
## Suavização do olhar (quanto maior, mais rápido segue o dedo).
const SUAVIZACAO_OLHAR := 28.0

@export var controles: ConfigControles

## Entrada do joystick em relação à câmera: x = direita, y = trás (tela).
var entrada_mover := Vector2.ZERO
var olhos: Node3D
var pitch := -6.0
## Autojogo (testes/demonstração): um cérebro de bot controla este atleta.
var controlado_por_bot := false

var _yaw_alvo := 0.0
var _pitch_alvo := -6.0
var _fase_passada := 0.0
## Afundo da cabeça na aterrissagem (0–1, decai) e inclinação lateral atual (graus).
var _afundo := 0.0
var _rolagem := 0.0
## Multiplicador do balanço da câmera (menu de configurações; 0 = câmera parada).
static var fator_balanco := 1.0

## Velocidade com que o afundo da aterrissagem volta e a inclinação lateral acompanha.
const RETORNO_AFUNDO := 6.0
const SUAVIZACAO_ROLAGEM := 8.0


func _ready() -> void:
	if controles:
		alcance_extra_ataque = controles.alcance_extra_ataque_m
		alcance_extra_toque = controles.alcance_extra_toque_m
		alcance_extra_manchete = controles.alcance_extra_manchete_m
		alcance_extra_bloqueio = controles.alcance_extra_bloqueio_m
		avanco_ataque = controles.avanco_contato_ataque_m
		avanco_toque = controles.avanco_contato_toque_m
	super._ready()
	aterrissou.connect(func(): _afundo = 1.0)
	olhos = Node3D.new()
	olhos.name = "Olhos"
	add_child(olhos)
	_yaw_alvo = yaw
	_atualizar_olhos(0.0)


## Gira a visão a partir do arrasto do dedo (pixels).
func olhar(delta_pixels: Vector2) -> void:
	var s := controles.sensibilidade
	_yaw_alvo -= delta_pixels.x * s
	var sinal := 1.0 if controles.inverter_y else -1.0
	_pitch_alvo = clampf(_pitch_alvo + delta_pixels.y * s * sinal, PITCH_MIN, PITCH_MAX)


func definir_direcao(yaw_graus: float, pitch_graus: float) -> void:
	_yaw_alvo = yaw_graus
	_pitch_alvo = pitch_graus
	yaw = yaw_graus
	pitch = pitch_graus


func passo(dt: float) -> void:
	if controlado_por_bot:
		_yaw_alvo = yaw
		super.passo(dt)
		return
	# No peixinho e caído o corpo não gira com o dedo (só a cabeça, levemente).
	if estado != Estado.PEIXINHO and estado != Estado.CAIDO:
		var d := Vector3(entrada_mover.x, 0.0, entrada_mover.y).limit_length(1.0)
		direcao_desejada = d.rotated(Vector3.UP, deg_to_rad(yaw))
	else:
		direcao_desejada = Vector3.ZERO
	super.passo(dt)


func _process(dt: float) -> void:
	super._process(dt)
	var k := 1.0 - exp(-SUAVIZACAO_OLHAR * dt)
	if estado != Estado.PEIXINHO and estado != Estado.CAIDO:
		yaw = lerpf(yaw, _yaw_alvo, k)
	pitch = lerpf(pitch, _pitch_alvo, k)
	_atualizar_olhos(dt)


func _atualizar_olhos(dt: float) -> void:
	var rapidez := Vector2(velocidade.x, velocidade.z).length()
	var altura := config.altura_olhos()
	var pitch_extra := 0.0
	match estado:
		Estado.CHAO:
			_fase_passada += dt * rapidez * 2.0
		Estado.CARREGANDO:
			altura -= 0.25 * carga  # agachado juntando força
		Estado.PEIXINHO:
			altura = lerpf(altura, 0.55, 0.6)
			pitch_extra = -12.0
		Estado.CAIDO:
			altura = lerpf(0.35, config.altura_olhos(), pose.progresso * pose.progresso)
	var balanco := sin(_fase_passada * TAU) * config.balanco_cabeca * minf(rapidez / 3.0, 1.0) * fator_balanco
	_afundo = maxf(_afundo - dt * RETORNO_AFUNDO, 0.0)
	altura -= config.mergulho_aterrissagem * sin(_afundo * PI * 0.5) * fator_balanco
	# Correndo de lado a cabeça inclina um pouco para o lado do movimento.
	var lateral := velocidade.rotated(Vector3.UP, -deg_to_rad(yaw)).x if estado == Estado.CHAO else 0.0
	var rol_alvo := -clampf(lateral / config.vel_max_lateral, -1.0, 1.0) * config.inclinacao_lateral * fator_balanco
	_rolagem = lerpf(_rolagem, rol_alvo, 1.0 - exp(-SUAVIZACAO_ROLAGEM * dt))
	olhos.position = Vector3(0.0, altura + balanco, 0.0)
	olhos.rotation = Vector3(deg_to_rad(pitch + pitch_extra), deg_to_rad(yaw), deg_to_rad(_rolagem))
	pose.olhar_para = olhos.global_position - olhos.global_basis.z * 5.0


## Ponto no chão para onde o centro da tela aponta (mira de ataque/saque).
## Se apontar para o céu ou para o próprio lado, devolve um ponto no fundo do adversário.
func ponto_mirado(quadra: ConfigQuadra) -> Vector3:
	var origem := olhos.global_position
	var dir := -olhos.global_basis.z
	var p := Vector3.ZERO
	if dir.y < -0.02:
		p = origem + dir * (origem.y / -dir.y)
	else:
		p = origem + Vector3(dir.x, 0.0, dir.z).normalized() * 14.0
	var fundo := quadra.meio_comprimento()
	# Mantém do lado adversário (sinal oposto ao meu lado), mas deixa errar para fora.
	var z_adv := -float(lado)
	if signf(p.z) != z_adv:
		# Mirando no próprio lado (olhando para baixo): leva a mira para o meio da quadra adversária.
		p.z = z_adv * quadra.meio_comprimento() * 0.5
	p.z = clampf(p.z, -fundo - 3.0, fundo + 3.0)
	p.x = clampf(p.x, -quadra.meia_largura() - 3.0, quadra.meia_largura() + 3.0)
	p.y = 0.0
	return p


## Ponto do chão para onde a câmera olha, sem forçar o lado (INF = olhando para cima/horizonte).
func ponto_olhado_chao() -> Vector3:
	var origem := olhos.global_position
	var dir := -olhos.global_basis.z
	if dir.y > -0.05:
		return Vector3.INF
	var p := origem + dir * (origem.y / -dir.y)
	p.y = 0.0
	return p


## Yaw (graus) para onde a câmera olha — para escolher o levantamento pela direção.
func yaw_olhar() -> float:
	return yaw
