## O atleta controlado pelo jogador, em primeira pessoa.
## Movimento com aceleração e frenagem humanas (sem teleporte), salto com
## impulsão real e olhar livre. Não usa o motor de física: integra a própria
## posição no passo fixo, de forma previsível (igual no celular, Web e testes).
class_name AtletaJogador
extends Node3D

const GRAVIDADE := 9.81
## Limites de giro vertical da cabeça (graus).
const PITCH_MIN := -80.0
const PITCH_MAX := 80.0

@export var atleta: ConfigAtleta
@export var controles: ConfigControles

## Entrada vinda dos controles touch/teclado (preenchida por fora a cada quadro).
var entrada_mover := Vector2.ZERO
var pediu_salto := false

## Área onde o atleta pode andar (fica dentro do alambrado).
var limite_x := 7.0
var limite_z_min := 0.3
var limite_z_max := 13.0

var velocidade := Vector3.ZERO
var no_chao := true
var olhos: Node3D

var _yaw := 0.0
var _pitch := -4.0
var _pos_anterior := Vector3.ZERO
var _pos_atual := Vector3.ZERO
var _fase_passada := 0.0


func _ready() -> void:
	olhos = Node3D.new()
	olhos.name = "Olhos"
	add_child(olhos)
	_pos_atual = position
	_pos_anterior = position
	_atualizar_olhos(0.0)


## Gira a visão (graus) a partir do arrasto do dedo.
func olhar(delta_pixels: Vector2) -> void:
	var s := controles.sensibilidade
	_yaw -= delta_pixels.x * s
	var sinal := 1.0 if controles.inverter_y else -1.0
	_pitch = clampf(_pitch + delta_pixels.y * s * sinal, PITCH_MIN, PITCH_MAX)


func definir_direcao(yaw_graus: float, pitch_graus: float) -> void:
	_yaw = yaw_graus
	_pitch = pitch_graus


func _physics_process(dt: float) -> void:
	_pos_anterior = _pos_atual
	_mover_horizontal(dt)
	_mover_vertical(dt)
	_pos_atual += velocidade * dt
	_pos_atual.x = clampf(_pos_atual.x, -limite_x, limite_x)
	_pos_atual.z = clampf(_pos_atual.z, limite_z_min, limite_z_max)
	if _pos_atual.y <= 0.0:
		_pos_atual.y = 0.0
		velocidade.y = 0.0
		no_chao = true


func _process(_delta: float) -> void:
	# Interpola entre passos fixos para o movimento ficar liso em qualquer fps.
	var f := Engine.get_physics_interpolation_fraction()
	position = _pos_anterior.lerp(_pos_atual, f)
	_atualizar_olhos(_delta)


## Aceleração humana: a velocidade se aproxima do alvo aos poucos.
func _mover_horizontal(dt: float) -> void:
	var e := entrada_mover.limit_length(1.0)
	# Frente = -Z local. Velocidade máxima depende da direção (frente/lado/trás).
	var vmax_z := atleta.vel_max_frente if e.y < 0.0 else atleta.vel_max_tras
	var local := Vector3(e.x * atleta.vel_max_lateral, 0.0, e.y * vmax_z)
	var alvo := local.rotated(Vector3.UP, deg_to_rad(_yaw))
	var atual := Vector3(velocidade.x, 0.0, velocidade.z)
	if not no_chao:
		alvo = atual  # no ar não dá para mudar a direção
	var taxa := atleta.aceleracao if alvo.length() > atual.length() else atleta.frenagem
	atual = atual.move_toward(alvo, taxa * dt)
	velocidade.x = atual.x
	velocidade.z = atual.z


func _mover_vertical(dt: float) -> void:
	if pediu_salto and no_chao:
		velocidade.y = atleta.velocidade_salto(GRAVIDADE)
		no_chao = false
	pediu_salto = false
	if not no_chao:
		velocidade.y -= GRAVIDADE * dt


func _atualizar_olhos(delta: float) -> void:
	var rapidez := Vector2(velocidade.x, velocidade.z).length()
	if no_chao:
		_fase_passada += delta * rapidez * 2.2
	var balanco := sin(_fase_passada * TAU) * atleta.balanco_cabeca * minf(rapidez / 3.0, 1.0)
	olhos.position = Vector3(0.0, atleta.altura_olhos() + balanco, 0.0)
	olhos.rotation = Vector3(deg_to_rad(_pitch), deg_to_rad(_yaw), 0.0)


func rapidez_horizontal() -> float:
	return Vector2(velocidade.x, velocidade.z).length()
