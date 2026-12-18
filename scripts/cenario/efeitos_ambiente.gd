## Efeitos baratos que reagem ao jogo, criados pelo ConstrutorCenario (assim valem em qualquer cena):
## - sombra mole embaixo de cada atleta (um MultiMesh = 1 draw call, encolhe no pulo);
## - poeira nos passos, saltos, pousos, mergulhos e quiques da bola (poucos CPUParticles3D
##   reaproveitados em fila);
## - balanço da rede quando a bola bate nela (só um parâmetro do shader da rede).
## Acha atletas e bola olhando os irmãos do cenário no mundo; sem atletas, não faz nada.
class_name EfeitosAmbiente
extends Node3D

var _quadra: ConfigQuadra
var _cfg: ConfigEfeitos
var _mat_rede: ShaderMaterial
var _atletas: Array[Atleta] = []
var _bola: Bola
# Sombras.
var _multi: MultiMesh
var _sombras: MultiMeshInstance3D
# Poeira.
var _puffs: Array[CPUParticles3D] = []
var _proximo_puff := 0
var _metros := {}  # Atleta -> metros andados desde o último passo
var _estado_antes := {}  # Atleta -> Atleta.Estado do quadro anterior (para ver o mergulho)
# Rede.
var _t_rede := -1.0
var _bola_na_rede := false
var _z_anterior := 0.0


func configurar(q: ConfigQuadra, c: ConfigEfeitos, mat_rede: ShaderMaterial) -> void:
	_quadra = q
	_cfg = c
	_mat_rede = mat_rede


func _ready() -> void:
	_criar_poeira()
	var mundo := get_parent().get_parent()
	if mundo == null:
		return
	for filho in mundo.get_children():
		_ao_entrar(filho)
	mundo.child_entered_tree.connect(_ao_entrar)


func _ao_entrar(n: Node) -> void:
	if n is Atleta and not _atletas.has(n):
		var a := n as Atleta
		_atletas.append(a)
		a.aterrissou.connect(_ao_pouso.bind(a))
		a.saltou.connect(_ao_salto.bind(a))
		_preparar_sombras()
	elif n is Bola:
		_bola = n
		if not _bola.quicou.is_connected(_ao_quique):
			_bola.quicou.connect(_ao_quique)


# ---------------------------------------------------------------- sombras

func _preparar_sombras() -> void:
	if _sombras == null:
		var quad := PlaneMesh.new()
		quad.size = Vector2.ONE
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/sombra_atleta.gdshader")
		mat.set_shader_parameter("cor", Vector3(_cfg.cor_sombra.r, _cfg.cor_sombra.g, _cfg.cor_sombra.b))
		quad.material = mat
		_multi = MultiMesh.new()
		_multi.transform_format = MultiMesh.TRANSFORM_3D
		_multi.use_colors = true
		_multi.mesh = quad
		_sombras = MultiMeshInstance3D.new()
		_sombras.multimesh = _multi
		_sombras.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sombras.custom_aabb = AABB(Vector3(-40, -1, -40), Vector3(80, 4, 80))
		add_child(_sombras)
	_multi.instance_count = _atletas.size()
	_multi.visible_instance_count = _atletas.size()


func _atualizar_sombras() -> void:
	for i in _atletas.size():
		var a := _atletas[i]
		var p := a.global_position
		# Altura do corpo acima do chão: no ar a sombra encolhe e clareia.
		var h := maxf(p.y, 0.0)
		var f := clampf(1.0 - h / _cfg.altura_sumir_sombra, 0.0, 1.0)
		var raio := _cfg.raio_sombra * lerpf(0.6, 1.0, f) * 2.0
		var t := Transform3D(Basis.from_scale(Vector3(raio, 1.0, raio)),
			Vector3(p.x, _cfg.altura_sombra_chao, p.z))
		_multi.set_instance_transform(i, t)
		_multi.set_instance_color(i, Color(1, 1, 1, _cfg.opacidade_sombra * f))


# ---------------------------------------------------------------- poeira

func _criar_poeira() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# BILLBOARD_PARTICLES: encara a câmera e respeita a escala de cada partícula.
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.disable_receive_shadows = true
	# Antes o quad aparecia como um quadrado branco: agora é um disco (miolo + aro), estilo pixel.
	mat.albedo_texture = _textura_disco()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	quad.material = mat
	var rampa := Gradient.new()
	rampa.set_color(0, _cfg.cor_poeira)
	rampa.set_color(1, Color(_cfg.cor_poeira, 0.0))
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 0.5))
	curva.add_point(Vector2(1.0, 1.5))
	for i in _cfg.puffs_max:
		var p := CPUParticles3D.new()
		p.mesh = quad
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 0.95
		p.lifetime = _cfg.duracao_poeira
		p.direction = Vector3.UP
		p.spread = 75.0
		p.gravity = Vector3(0, -0.6, 0)
		p.initial_velocity_min = _cfg.vel_poeira * 0.4
		p.initial_velocity_max = _cfg.vel_poeira
		p.damping_min = 1.2
		p.damping_max = 2.0
		p.scale_amount_min = _cfg.tamanho_poeira * 0.7
		p.scale_amount_max = _cfg.tamanho_poeira
		p.scale_amount_curve = curva
		p.color_ramp = rampa
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.2
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_puffs.append(p)


## Disco da poeira em degraus (miolo mais forte, aro mais fraco, fora transparente).
func _textura_disco() -> GradientTexture2D:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, _cfg.miolo_poeira, _cfg.aro_poeira])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = _cfg.resolucao_poeira
	t.height = _cfg.resolucao_poeira
	return t


## Solta um puff de poeira com `n` partículas nos pés de um atleta (reaproveita o mais antigo).
func _soltar_poeira(pos: Vector3, n: int) -> void:
	if _puffs.is_empty():
		return
	var p := _puffs[_proximo_puff]
	_proximo_puff = (_proximo_puff + 1) % _puffs.size()
	p.amount = maxi(n, 1)
	p.global_position = Vector3(pos.x, _cfg.altura_sombra_chao + 0.05, pos.z)
	p.initial_velocity_max = _cfg.vel_poeira
	p.restart()
	p.emitting = true


## Bola batendo no chão: poeirinha proporcional à força da batida.
func _ao_quique(ponto: Vector3, vel_impacto: float) -> void:
	if vel_impacto < _cfg.vel_min_quique:
		return
	var f := clampf(vel_impacto / _cfg.vel_quique_cheio, 0.0, 1.0)
	_soltar_poeira(ponto, roundi(lerpf(_cfg.particulas_quique * 0.4, _cfg.particulas_quique, f)))


## Mergulho: puff ao sair do chão e um maior (com o rastro à frente) ao cair deslizando.
func _mergulhos() -> void:
	for a in _atletas:
		var antes: int = _estado_antes.get(a, a.estado)
		if a.estado != antes:
			var frente := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(a.yaw))
			if a.estado == Atleta.Estado.PEIXINHO:
				_soltar_poeira(a.posicao_fisica(), _cfg.particulas_salto)
			elif a.estado == Atleta.Estado.CAIDO and antes == Atleta.Estado.PEIXINHO:
				var p := a.posicao_fisica()
				_soltar_poeira(p + frente * _cfg.avanco_poeira_mergulho, _cfg.particulas_mergulho)
				_soltar_poeira(p, _cfg.particulas_pouso)
		_estado_antes[a] = a.estado


func _ao_pouso(a: Atleta) -> void:
	_soltar_poeira(a.posicao_fisica(), _cfg.particulas_pouso)


func _ao_salto(_impulso: float, a: Atleta) -> void:
	_soltar_poeira(a.posicao_fisica(), _cfg.particulas_salto)


func _passos(dt: float) -> void:
	for a in _atletas:
		var v := Vector2(a.velocidade.x, a.velocidade.z).length()
		if not a.no_chao() or v < _cfg.vel_min_passo:
			_metros[a] = 0.0
			continue
		var m: float = _metros.get(a, 0.0) + v * dt
		if m >= _cfg.metros_por_passo:
			m = 0.0
			_soltar_poeira(a.posicao_fisica(), _cfg.particulas_passo)
		_metros[a] = m


# ---------------------------------------------------------------- rede

func _rede() -> void:
	if _mat_rede == null or _bola == null or not _bola.ativa:
		return
	var f := _bola.fisica
	var topo := _quadra.altura_rede
	var base := topo - _quadra.faixa_rede
	var raio := f.raio()
	var cruzou := signf(f.posicao.z) != signf(_z_anterior) and absf(f.posicao.z - _z_anterior) < 1.5
	_z_anterior = f.posicao.z
	var perto := (absf(f.posicao.z) < raio + 0.12 or cruzou) and f.posicao.y > base - raio \
		and f.posicao.y < topo + raio and absf(f.posicao.x) < _quadra.comprimento_rede * 0.5
	# Toque = entrou na faixa da rede com velocidade (a bola que só passa por cima não conta).
	if perto and not _bola_na_rede and f.velocidade.length() >= _cfg.vel_min_toque_rede:
		_t_rede = 0.0
		_mat_rede.set_shader_parameter("impacto_pos", Vector2(f.posicao.x, clampf(f.posicao.y, base, topo)))
		_mat_rede.set_shader_parameter("impacto_dir", signf(f.velocidade.z) if f.velocidade.z != 0.0 else 1.0)
		_mat_rede.set_shader_parameter("balanco_amp",
			_cfg.balanco_amplitude * clampf(f.velocidade.length() / 14.0, 0.35, 1.0))
		_mat_rede.set_shader_parameter("balanco_dur", _cfg.balanco_duracao)
		_mat_rede.set_shader_parameter("balanco_freq", _cfg.balanco_frequencia)
		_mat_rede.set_shader_parameter("balanco_alcance", _cfg.balanco_alcance)
	_bola_na_rede = perto


func _atualizar_rede(dt: float) -> void:
	if _t_rede < 0.0 or _mat_rede == null:
		return
	_t_rede += dt
	if _t_rede > _cfg.balanco_duracao:
		_t_rede = -1.0
	_mat_rede.set_shader_parameter("impacto_t", _t_rede)


func _process(dt: float) -> void:
	if _atletas.is_empty():
		return
	_atualizar_sombras()
	_passos(dt)
	_mergulhos()
	_rede()
	_atualizar_rede(dt)
