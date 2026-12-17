## Marcador no chão mostrando para onde a bola vai (anel + texto) e, opcionalmente,
## o arco da trajetória prevista. Desenhado na camada da bola (nítido, sem pixelização).
class_name MarcadorAlvo
extends Node3D

## Raio do anel (m), espessura do traço (m) e altura acima do chão (m).
const RAIO := 0.45
const ESPESSURA := 0.06
const ALTURA_CHAO := 0.03
## Tamanho do texto e distância dele acima do anel (m).
const TAMANHO_TEXTO := 64
const ALTURA_TEXTO := 0.55
## Arco: bolinhas (raio em m) a cada tantos pontos da trajetória, até um máximo.
const RAIO_PONTO_ARCO := 0.06
const MAX_PONTOS_ARCO := 48
## Pulsação do anel (vezes por segundo e quanto cresce).
const PULSO_HZ := 1.6
const PULSO_ESCALA := 0.12

var cor := Color("d9b45a"):
	set(v):
		cor = v
		if _material != null:
			_material.albedo_color = v
			_material_arco.albedo_color = Color(v, 0.75)
			_texto.modulate = v

var _anel: MeshInstance3D
var _texto: Label3D
var _arco: MultiMeshInstance3D
var _multi := MultiMesh.new()
var _material: StandardMaterial3D
var _material_arco: StandardMaterial3D
var _tempo := 0.0


func _init() -> void:
	var camada := 1 << (PipelinePixel.CAMADA_BOLA - 1)
	_material = _criar_material(cor)
	_material_arco = _criar_material(Color(cor, 0.75))
	var toro := TorusMesh.new()
	toro.inner_radius = RAIO - ESPESSURA
	toro.outer_radius = RAIO
	toro.rings = 24
	toro.ring_segments = 6
	_anel = MeshInstance3D.new()
	_anel.mesh = toro
	_anel.material_override = _material
	_anel.layers = camada
	_anel.position.y = ALTURA_CHAO
	_anel.scale.y = 0.2  # achata o toro: vira um anel no chão
	add_child(_anel)
	_texto = Label3D.new()
	_texto.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_texto.font_size = TAMANHO_TEXTO
	_texto.pixel_size = 0.004
	_texto.outline_size = 12
	_texto.outline_modulate = Color("0d1222")
	_texto.no_depth_test = true
	_texto.modulate = cor
	_texto.layers = camada
	_texto.position.y = ALTURA_TEXTO
	add_child(_texto)
	var esfera := SphereMesh.new()
	esfera.radius = RAIO_PONTO_ARCO
	esfera.height = RAIO_PONTO_ARCO * 2.0
	esfera.radial_segments = 6
	esfera.rings = 3
	_multi.transform_format = MultiMesh.TRANSFORM_3D
	_multi.mesh = esfera
	_multi.instance_count = MAX_PONTOS_ARCO
	_multi.visible_instance_count = 0
	_arco = MultiMeshInstance3D.new()
	_arco.multimesh = _multi
	_arco.material_override = _material_arco
	_arco.layers = camada
	_arco.top_level = true
	add_child(_arco)
	visible = false


static func _criar_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = true
	m.render_priority = 10
	return m


## Mostra o marcador em `ponto` (no chão) com um texto curto.
func mostrar(ponto: Vector3, texto := "") -> void:
	global_position = Vector3(ponto.x, 0.0, ponto.z)
	_texto.text = texto
	_texto.visible = texto != ""
	visible = true


func esconder() -> void:
	visible = false
	limpar_arco()


## Desenha o arco da trajetória prevista (bolinhas espaçadas ao longo dos pontos).
func definir_arco(pontos: PackedVector3Array) -> void:
	if pontos.size() < 2:
		limpar_arco()
		return
	var passo := maxi(1, ceili(float(pontos.size()) / MAX_PONTOS_ARCO))
	var n := 0
	for i in range(0, pontos.size(), passo):
		_multi.set_instance_transform(n, Transform3D(Basis.IDENTITY, pontos[i]))
		n += 1
		if n >= MAX_PONTOS_ARCO:
			break
	_multi.visible_instance_count = n


func limpar_arco() -> void:
	_multi.visible_instance_count = 0


func _process(dt: float) -> void:
	if not visible:
		return
	_tempo += dt
	var s := 1.0 + PULSO_ESCALA * sin(_tempo * TAU * PULSO_HZ)
	_anel.scale = Vector3(s, 0.2, s)
