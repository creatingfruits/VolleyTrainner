## Monta a renderização em duas camadas:
## 1) MUNDO: desenhado em baixa resolução, ampliado "nearest" + pós-processo pixelado.
## 2) BOLA: bola e sombra em resolução cheia, por cima, para nunca "sumir" no pixelado.
##    Os jogadores têm uma cópia invisível (camada OCLUSOR) que só escreve profundidade,
##    então a bola some atrás deles como na vida real.
class_name PipelinePixel
extends Control

const CAMADA_MUNDO := 1
const CAMADA_BOLA := 2
const CAMADA_OCLUSOR := 3

var grafico: ConfigGrafico
var viewport_mundo: SubViewport
var viewport_bola: SubViewport
var camera_mundo: Camera3D
var camera_bola: Camera3D
var _container_mundo: SubViewportContainer
var _olhos: Node3D


func _init(config: ConfigGrafico) -> void:
	grafico = config
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container_mundo = _criar_container(grafico.fator_resolucao)
	viewport_mundo = _container_mundo.get_child(0)
	_container_mundo.material = _material_pos()
	var container_bola := _criar_container(1)
	viewport_bola = container_bola.get_child(0)
	# O viewport transparente já entrega cor com alfa pré-multiplicado: sem isso o que é
	# semitransparente (rastro, anéis) fica escurecido.
	var mistura := CanvasItemMaterial.new()
	mistura.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	container_bola.material = mistura
	viewport_bola.transparent_bg = true

	camera_mundo = Camera3D.new()
	camera_mundo.cull_mask = _bit(CAMADA_MUNDO)
	camera_mundo.near = 0.05
	camera_mundo.far = 400.0
	camera_mundo.current = true
	viewport_mundo.add_child(camera_mundo)
	camera_bola = Camera3D.new()
	camera_bola.cull_mask = _bit(CAMADA_BOLA) | _bit(CAMADA_OCLUSOR)
	camera_bola.near = 0.05
	camera_bola.far = 400.0
	camera_bola.current = true
	var amb := Environment.new()
	amb.background_mode = Environment.BG_CLEAR_COLOR
	amb.background_color = Color(0, 0, 0, 0)
	amb.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	amb.ambient_light_color = Color("8d97b8")
	amb.ambient_light_energy = 0.6
	camera_bola.environment = amb
	viewport_bola.add_child(camera_bola)


## Nó onde o mundo 3D deve ser adicionado (as duas câmeras veem o mesmo mundo).
func raiz_mundo() -> Node:
	return viewport_mundo


## Os olhos do atleta são só uma "marca" (Node3D): as duas câmeras copiam a posição deles.
func seguir(olhos: Node3D, fov: float) -> void:
	_olhos = olhos
	definir_fov(fov)


func definir_fov(fov: float) -> void:
	camera_mundo.fov = fov
	camera_bola.fov = fov


## Tremor da câmera (impacto): deslocamento em metros e rotação em graus, somados aos olhos.
var tremor_deslocamento := Vector3.ZERO
var tremor_rotacao := Vector3.ZERO


func _process(_delta: float) -> void:
	if _olhos == null:
		return
	var t := _olhos.global_transform
	if tremor_deslocamento != Vector3.ZERO or tremor_rotacao != Vector3.ZERO:
		var r := tremor_rotacao * (PI / 180.0)
		t.basis = t.basis * Basis.from_euler(r)
		t.origin += t.basis * tremor_deslocamento
	camera_mundo.global_transform = t
	camera_bola.global_transform = t


func aplicar_grafico() -> void:
	_container_mundo.stretch_shrink = grafico.fator_resolucao
	_container_mundo.material = _material_pos()


static func _bit(camada: int) -> int:
	return 1 << (camada - 1)


func _criar_container(reducao: int) -> SubViewportContainer:
	var c := SubViewportContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.stretch = true
	c.stretch_shrink = reducao
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := SubViewport.new()
	v.msaa_3d = Viewport.MSAA_DISABLED
	v.audio_listener_enable_3d = reducao != 1
	c.add_child(v)
	add_child(c)
	return c


func _material_pos() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/pixel_pos.gdshader")
	m.set_shader_parameter("niveis", float(grafico.niveis_cor))
	m.set_shader_parameter("saturacao", grafico.saturacao)
	m.set_shader_parameter("usar_dither", grafico.dithering)
	m.set_shader_parameter("forca_dither", grafico.forca_dither)
	var t := grafico.tinta
	m.set_shader_parameter("tinta", Vector3(t.r, t.g, t.b))
	m.set_shader_parameter("vinheta", grafico.vinheta)
	return m
