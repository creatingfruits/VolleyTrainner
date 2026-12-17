## A bola no jogo: roda a FisicaBola em passo fixo e desenha bola + sombra
## na camada de resolução cheia (ver PipelinePixel).
class_name Bola
extends Node3D

## Ordem de desenho entre transparentes: oclusores primeiro, depois sombra e bola.
const PRIORIDADE_OCLUSOR := -20
const PRIORIDADE_SOMBRA := 5
const PRIORIDADE_BOLA := 10
## A sombra cresce e clareia com a altura da bola.
const SOMBRA_ESCALA_POR_METRO := 0.06
const SOMBRA_ALTURA_SUMICO := 12.0

@export var config_bola: ConfigBola
@export var config_quadra: ConfigQuadra

var fisica: FisicaBola
var ativa := false

var _malha: MeshInstance3D
var _sombra: MeshInstance3D
var _mat_sombra: ShaderMaterial
var _pos_anterior := Vector3.ZERO
var _rot_acumulada := Basis.IDENTITY


func _ready() -> void:
	fisica = FisicaBola.new(config_bola, config_quadra)
	_criar_visual()
	visible = false


func lancar(pos: Vector3, vel: Vector3, giro := Vector3.ZERO, semente := 0) -> void:
	fisica.lancar(pos, vel, giro, semente)
	_pos_anterior = pos
	ativa = true
	visible = true


func _physics_process(dt: float) -> void:
	if not ativa:
		return
	_pos_anterior = fisica.posicao
	fisica.passo(dt)
	_rot_acumulada = _rot_acumulada.rotated(
		fisica.giro.normalized() if fisica.giro.length() > 0.01 else Vector3.UP,
		fisica.giro.length() * dt).orthonormalized()


func _process(_delta: float) -> void:
	if not ativa:
		return
	var f := Engine.get_physics_interpolation_fraction()
	var p := _pos_anterior.lerp(fisica.posicao, f)
	_malha.global_position = p
	_malha.basis = _rot_acumulada
	var altura := maxf(p.y - fisica.raio(), 0.0)
	_sombra.global_position = Vector3(p.x, 0.012, p.z)
	var escala := 1.0 + altura * SOMBRA_ESCALA_POR_METRO
	_sombra.scale = Vector3(escala, 1.0, escala)
	_mat_sombra.set_shader_parameter("opacidade",
		0.55 * clampf(1.0 - altura / SOMBRA_ALTURA_SUMICO, 0.25, 1.0))


func recolher() -> void:
	ativa = false
	visible = false


func _criar_visual() -> void:
	var r := fisica.raio()
	var esfera := SphereMesh.new()
	esfera.radius = r
	esfera.height = r * 2.0
	esfera.radial_segments = 20
	esfera.rings = 10
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/bola.gdshader")
	mat.render_priority = PRIORIDADE_BOLA
	var contorno := ShaderMaterial.new()
	contorno.shader = load("res://shaders/bola_contorno.gdshader")
	contorno.render_priority = PRIORIDADE_BOLA
	mat.next_pass = contorno
	_malha = _instancia(esfera, mat)
	_malha.top_level = true

	var disco := PlaneMesh.new()
	disco.size = Vector2(r * 2.4, r * 2.4)
	_mat_sombra = ShaderMaterial.new()
	_mat_sombra.shader = load("res://shaders/sombra_bola.gdshader")
	_mat_sombra.render_priority = PRIORIDADE_SOMBRA
	_sombra = _instancia(disco, _mat_sombra)
	_sombra.top_level = true


func _instancia(malha: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = malha
	m.material_override = mat
	m.layers = 1 << (PipelinePixel.CAMADA_BOLA - 1)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


## Cria uma cópia invisível de uma malha (de um jogador) que esconde a bola atrás dela.
static func criar_oclusor(origem: MeshInstance3D) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = origem.mesh
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/oclusor.gdshader")
	mat.render_priority = PRIORIDADE_OCLUSOR
	o.material_override = mat
	o.layers = 1 << (PipelinePixel.CAMADA_OCLUSOR - 1)
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	origem.add_child(o)
	return o
