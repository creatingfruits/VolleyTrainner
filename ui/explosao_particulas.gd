## Explosão de partículas barata (CPUParticles3D, uma vez só, poucos elementos): confete,
## estilhaços e faíscas. Quadradinhos virados para a câmera na camada nítida. Tudo é criado
## no começo; para disparar de novo só reinicia (nada de malha nova por jogada).
class_name ExplosaoParticulas
extends CPUParticles3D

enum Tipo { CONFETE, ESTILHACO, FAISCA }

## Confete: quantidade, vida (s), tamanho (m), altura de onde cai (m) e área (m) onde nasce.
const CONFETE_QTD := 44
const CONFETE_VIDA := 1.7
const CONFETE_TAMANHO := Vector2(0.05, 0.1)
const CONFETE_ALTURA := 3.4
const CONFETE_AREA := Vector3(3.2, 0.3, 3.4)
const CONFETE_VELOCIDADE := Vector2(0.5, 3.0)
const CONFETE_GRAVIDADE := -3.2
const CONFETE_ARRASTO := 1.2
## Estilhaço (bloqueio quebrado): pedaços que voam para os lados e caem.
const ESTILHACO_QTD := 18
const ESTILHACO_VIDA := 0.65
const ESTILHACO_TAMANHO := Vector2(0.04, 0.09)
const ESTILHACO_VELOCIDADE := Vector2(2.5, 6.0)
const ESTILHACO_GRAVIDADE := -9.0
## Faísca (impacto forte): pontinhos curtos.
const FAISCA_QTD := 10
const FAISCA_VIDA := 0.35
const FAISCA_TAMANHO := Vector2(0.025, 0.06)
const FAISCA_VELOCIDADE := Vector2(1.5, 4.5)
const FAISCA_GRAVIDADE := -4.0
## Fim da vida: encolhe até esta fração do tamanho.
const ESCALA_FINAL := 0.15
const PRIORIDADE := OndaImpacto.PRIORIDADE + 1

var tipo := Tipo.CONFETE


## `quantidade` > 0 troca o número de partículas (só use na criação).
func _init(tipo_ := Tipo.CONFETE, quantidade := 0) -> void:
	tipo = tipo_
	one_shot = true
	emitting = false
	explosiveness = 1.0
	local_coords = false
	layers = DesenhoChao.camada_nitida()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.no_depth_test = true
	mat.render_priority = PRIORIDADE
	quad.material = mat
	mesh = quad
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 1.0))
	curva.add_point(Vector2(0.7, 1.0))
	curva.add_point(Vector2(1.0, ESCALA_FINAL))
	scale_amount_curve = curva
	match tipo:
		Tipo.CONFETE:
			amount = quantidade if quantidade > 0 else CONFETE_QTD
			lifetime = CONFETE_VIDA
			emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			emission_box_extents = CONFETE_AREA
			direction = Vector3.UP
			spread = 180.0
			initial_velocity_min = CONFETE_VELOCIDADE.x
			initial_velocity_max = CONFETE_VELOCIDADE.y
			gravity = Vector3(0, CONFETE_GRAVIDADE, 0)
			damping_min = CONFETE_ARRASTO
			damping_max = CONFETE_ARRASTO * 1.8
			scale_amount_min = CONFETE_TAMANHO.x
			scale_amount_max = CONFETE_TAMANHO.y
			angle_min = 0.0
			angle_max = 360.0
			angular_velocity_min = -360.0
			angular_velocity_max = 360.0
		Tipo.ESTILHACO:
			amount = quantidade if quantidade > 0 else ESTILHACO_QTD
			lifetime = ESTILHACO_VIDA
			emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			emission_sphere_radius = 0.15
			direction = Vector3.UP
			spread = 180.0
			initial_velocity_min = ESTILHACO_VELOCIDADE.x
			initial_velocity_max = ESTILHACO_VELOCIDADE.y
			gravity = Vector3(0, ESTILHACO_GRAVIDADE, 0)
			scale_amount_min = ESTILHACO_TAMANHO.x
			scale_amount_max = ESTILHACO_TAMANHO.y
			angle_max = 360.0
			angular_velocity_min = -540.0
			angular_velocity_max = 540.0
		Tipo.FAISCA:
			amount = quantidade if quantidade > 0 else FAISCA_QTD
			lifetime = FAISCA_VIDA
			emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			emission_sphere_radius = 0.08
			direction = Vector3.UP
			spread = 180.0
			initial_velocity_min = FAISCA_VELOCIDADE.x
			initial_velocity_max = FAISCA_VELOCIDADE.y
			gravity = Vector3(0, FAISCA_GRAVIDADE, 0)
			scale_amount_min = FAISCA_TAMANHO.x
			scale_amount_max = FAISCA_TAMANHO.y
	visible = false


## Cores sorteadas por partícula (1 a 5 cores).
func definir_cores(cores: Array[Color]) -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array()
	g.colors = PackedColorArray()
	for i in cores.size():
		g.add_point(float(i) / maxf(cores.size() - 1, 1.0), cores[i])
	if cores.size() == 1:
		g.add_point(1.0, cores[0])
	color_initial_ramp = g


## Dispara a explosão em `ponto` (mundo).
func disparar(ponto: Vector3) -> void:
	DesenhoChao.posicionar(self, ponto)
	visible = true
	restart()
	emitting = true


func ativo() -> bool:
	return emitting
