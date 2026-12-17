## Marca no chão onde a bola caiu: anel ouro com ponto (DENTRO) ou "X" coral (FORA).
## Aparece com um pulinho, fica alguns segundos e some aos poucos. Os jogadores escondem a marca
## (respeita profundidade), como a bola.
class_name MarcaQueda
extends Node3D

## Tempo total visível (s) e quanto dele é o sumiço no fim (s).
@export var duracao := 2.0
@export var tempo_sumir := 0.5
## Tamanho do anel/X (m) — próximo do tamanho de uma bola marcada na areia/quadra.
const RAIO_ANEL := 0.3
const LARGURA_ANEL := 0.07
const RAIO_PONTO := 0.07
const TAMANHO_X := 0.32
const LARGURA_X := 0.11
const LADO_PLANO := 1.0
## Pulinho de entrada: começa nesta escala e chega a 1 neste tempo (s).
const ESCALA_INICIAL := 0.5
const TEMPO_ENTRADA := 0.18
## Curva do pulinho (<1 = sai rápido e freia no fim).
const CURVA_ENTRADA := 0.4

var _plano: MeshInstance3D
var _mat: ShaderMaterial
var _idade := 0.0


func _init() -> void:
	_mat = DesenhoChao.criar_material(false)
	_plano = DesenhoChao.criar_plano(LADO_PLANO, _mat)
	add_child(_plano)
	_mat.set_shader_parameter("raio_a", RAIO_ANEL)
	_mat.set_shader_parameter("largura_a", LARGURA_ANEL)
	_mat.set_shader_parameter("raio_ponto", RAIO_PONTO)
	_mat.set_shader_parameter("tamanho_x", TAMANHO_X)
	_mat.set_shader_parameter("largura_x", LARGURA_X)
	visible = false


func marcar(ponto: Vector3, dentro: bool) -> void:
	DesenhoChao.posicionar(self, Vector3(ponto.x, 0.0, ponto.z))
	# Gira a marca para a câmera: o "X" fica simétrico (não vira "+") visto do jogador.
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		var para_cam := cam.global_position - global_position
		rotation.y = atan2(para_cam.x, para_cam.z)
	var nada := Color(0, 0, 0, 0)
	_mat.set_shader_parameter("cor_a", DesenhoChao.COR_OURO if dentro else nada)
	_mat.set_shader_parameter("cor_ponto", DesenhoChao.COR_OURO if dentro else nada)
	_mat.set_shader_parameter("cor_x", nada if dentro else DesenhoChao.COR_CORAL)
	_idade = 0.0
	visible = true
	avancar(0.0)


func esconder() -> void:
	visible = false


func _process(dt: float) -> void:
	if visible:
		avancar(dt)


## Avança a animação (chamado pelo _process; público para testes).
func avancar(dt: float) -> void:
	_idade += dt
	if _idade >= duracao:
		esconder()
		return
	var entrada := clampf(_idade / TEMPO_ENTRADA, 0.0, 1.0)
	var s := lerpf(ESCALA_INICIAL, 1.0, ease(entrada, CURVA_ENTRADA))
	_plano.scale = Vector3(s, 1.0, s)
	_mat.set_shader_parameter("alfa", clampf((duracao - _idade) / tempo_sumir, 0.0, 1.0))
