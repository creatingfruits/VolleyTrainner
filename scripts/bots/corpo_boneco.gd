## Corpo low-poly de um atleta montado com primitivas, nas proporções humanas
## reais (segmentos como fração da altura, tabela antropométrica de Drillis/Contini).
## Etapa 1: pose parada. Animação procedural entra na Etapa 3.
class_name CorpoBoneco
extends Node3D

## Frações da altura total (antropometria média).
const F_PERNA := 0.53       # chão até o quadril
const F_TRONCO := 0.29      # quadril até o ombro
const F_CABECA := 0.13
const F_LARG_OMBRO := 0.26
const F_BRACO := 0.44       # ombro até a ponta dos dedos

@export var atleta: ConfigAtleta
@export var cor_camiseta := Color("2c3a5e")
@export var cor_short := Color("1d2440")
@export var cor_pele := Color("c9a58c")

var malhas: Array[MeshInstance3D] = []


func _ready() -> void:
	var h := atleta.altura
	var perna := h * F_PERNA
	var tronco := h * F_TRONCO
	var ombro := h * F_LARG_OMBRO
	var y_ombro := perna + tronco
	var braco := h * F_BRACO
	for lado in [-1.0, 1.0]:
		# Perna
		_capsula(Vector3(lado * h * 0.05, perna * 0.5, 0), h * 0.036, perna, cor_pele)
		# Braço caído ao lado do corpo, levemente aberto
		_capsula(Vector3(lado * (ombro * 0.5 + h * 0.03), y_ombro - braco * 0.5, 0),
			h * 0.03, braco, cor_pele, Vector3(0, 0, lado * 0.08))
	_caixa(Vector3(0, perna - 0.02, 0), Vector3(ombro * 0.78, h * 0.1, 0.22), cor_short)
	_caixa(Vector3(0, perna + tronco * 0.5, 0), Vector3(ombro, tronco, 0.24), cor_camiseta)
	_esfera(Vector3(0, y_ombro + h * F_CABECA * 0.55, 0), h * F_CABECA * 0.45, cor_pele)


func _material(cor: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = 1.0
	return m


func _adicionar(malha: Mesh, pos: Vector3, cor: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	mi.material_override = _material(cor)
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	malhas.append(mi)
	return mi


func _capsula(pos: Vector3, raio: float, altura: float, cor: Color, rot := Vector3.ZERO) -> void:
	var c := CapsuleMesh.new()
	c.radius = raio
	c.height = altura
	c.radial_segments = 8
	c.rings = 2
	_adicionar(c, pos, cor, rot)


func _caixa(pos: Vector3, tam: Vector3, cor: Color) -> void:
	var b := BoxMesh.new()
	b.size = tam
	_adicionar(b, pos, cor)


func _esfera(pos: Vector3, raio: float, cor: Color) -> void:
	var s := SphereMesh.new()
	s.radius = raio
	s.height = raio * 2.0
	s.radial_segments = 10
	s.rings = 6
	_adicionar(s, pos, cor)


## Cria oclusores para a bola sumir atrás deste corpo (decisão de realismo).
func criar_oclusores() -> void:
	for m in malhas:
		Bola.criar_oclusor(m)
