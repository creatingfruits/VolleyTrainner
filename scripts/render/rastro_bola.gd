## Rastro colorido atrás da bola rápida (cortada, saque forte), na cor do time que bateu.
## Fita virada para a câmera, grossa na bola e afinando/sumindo na cauda. Guarda as últimas
## posições num buffer circular de tamanho fixo (não cresce) e redesenha uma ImmediateMesh
## reaproveitada. Quem chama decide quando ligar (ex.: velocidade acima de um limite).
class_name RastroBola
extends Node3D

## Quantos pontos o rastro guarda, distância mínima entre pontos (m) e vida de cada ponto (s).
const MAX_PONTOS := 24
const ESPACO_MIN := 0.12
@export var vida_ponto := 0.22
## Largura da fita na bola e na cauda (m) e transparência na bola.
const LARGURA_CABECA := 0.2
const LARGURA_CAUDA := 0.02
const ALFA_CABECA := 0.95
## Miolo claro: mistura da cor com branco na metade mais nova do rastro (fica "quente").
const MISTURA_BRANCO := 0.35

var _alvo: Node3D
var _ativo := false
var _cor := DesenhoChao.COR_OURO
## Buffer circular: posição e idade de cada ponto; `_inicio` = mais antigo, `_qtd` = usados.
var _pos := PackedVector3Array()
var _idade := PackedFloat32Array()
var _inicio := 0
var _qtd := 0
var _malha := ImmediateMesh.new()
var _instancia: MeshInstance3D
var _material := StandardMaterial3D.new()
var _desenhado := false


func _init() -> void:
	_pos.resize(MAX_PONTOS)
	_idade.resize(MAX_PONTOS)
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.vertex_color_use_as_albedo = true
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.render_priority = DesenhoChao.PRIORIDADE - 1
	_instancia = MeshInstance3D.new()
	_instancia.mesh = _malha
	_instancia.material_override = _material
	_instancia.layers = DesenhoChao.camada_nitida()
	_instancia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Pontos já estão no mundo: a malha não herda a posição deste nó.
	_instancia.top_level = true
	add_child(_instancia)


## Nó que o rastro acompanha (normalmente a bola).
func seguir(no: Node3D) -> void:
	_alvo = no


func ativar(cor: Color) -> void:
	_cor = cor
	_ativo = true


## Para de gravar pontos; a cauda que já existe some sozinha.
func desativar() -> void:
	_ativo = false


func ativo() -> bool:
	return _ativo


func quantidade_pontos() -> int:
	return _qtd


func capacidade() -> int:
	return _pos.size()


## Apaga tudo na hora (ex.: bola nova).
func limpar() -> void:
	_qtd = 0
	_inicio = 0
	_malha.clear_surfaces()
	_desenhado = false


func _process(dt: float) -> void:
	if _ativo and _alvo != null and _alvo.is_inside_tree():
		registrar_ponto(_alvo.global_position)
	if _qtd == 0 and not _desenhado:
		return
	envelhecer(dt)
	_desenhar()


## Grava uma posição (ignorada se perto demais da última). Público para testes.
func registrar_ponto(p: Vector3) -> void:
	if _qtd > 0 and _pos[_indice(_qtd - 1)].distance_squared_to(p) < ESPACO_MIN * ESPACO_MIN:
		# Perto demais: só arrasta a cabeça junto com a bola.
		_pos[_indice(_qtd - 1)] = p
		_idade[_indice(_qtd - 1)] = 0.0
		return
	if _qtd == MAX_PONTOS:
		_inicio = (_inicio + 1) % MAX_PONTOS
		_qtd -= 1
	var i := _indice(_qtd)
	_pos[i] = p
	_idade[i] = 0.0
	_qtd += 1


## Envelhece os pontos e solta os que passaram da vida. Público para testes.
func envelhecer(dt: float) -> void:
	for k in _qtd:
		_idade[_indice(k)] += dt
	while _qtd > 0 and _idade[_inicio] > vida_ponto:
		_inicio = (_inicio + 1) % MAX_PONTOS
		_qtd -= 1


func _indice(k: int) -> int:
	return (_inicio + k) % MAX_PONTOS


func _desenhar() -> void:
	_malha.clear_surfaces()
	_desenhado = false
	if _qtd < 2:
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var olho := cam.global_position
	_malha.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k in _qtd:
		var p := _pos[_indice(k)]
		# Direção ao longo do rastro (diferença com o vizinho) e lado = perpendicular à câmera.
		var a := _pos[_indice(maxi(k - 1, 0))]
		var b := _pos[_indice(mini(k + 1, _qtd - 1))]
		var lado := (b - a).cross(olho - p)
		if lado.length_squared() < 1e-8:
			lado = Vector3.UP
		lado = lado.normalized()
		# f = 0 na cauda (mais velho) e 1 na bola; também some com a idade.
		var f := float(k) / float(_qtd - 1)
		var vida := 1.0 - clampf(_idade[_indice(k)] / vida_ponto, 0.0, 1.0)
		var meia := lerpf(LARGURA_CAUDA, LARGURA_CABECA, f) * 0.5
		var cor := _cor.lerp(Color.WHITE, MISTURA_BRANCO * f)
		cor.a = ALFA_CABECA * sqrt(f) * vida
		_malha.surface_set_color(cor)
		_malha.surface_add_vertex(p - lado * meia)
		_malha.surface_set_color(cor)
		_malha.surface_add_vertex(p + lado * meia)
	_malha.surface_end()
	_desenhado = true
