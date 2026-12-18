## Mãos flutuantes do próprio jogador vistas em 1ª pessoa (+ antebraços quando a ação pede).
## Filho do nó dos olhos/câmera (o -Z dele é a direção do olhar). Mesmo toon/contorno dos corpos.
## Uma malha com esqueleto (4 ossos) = 1 draw call + contorno. Camada de render 1.
class_name MaosPrimeiraPessoa
extends Node3D

enum Osso { MAO_E, MAO_D, ANTEBRACO_E, ANTEBRACO_D }

const RIGIDEZ := 14.0
const RIGIDEZ_RAPIDA := 30.0
## Comprimento e raios do antebraço (m) e alcance máximo das mãos a partir do ombro.
const ANTEBRACO := 0.34
const RAIO_PUNHO := 0.03
const RAIO_COTOVELO := 0.037
const ALCANCE := 1.05
## As posições abaixo são escritas "perto" e empurradas para longe por este fator
## (mesmo lugar na tela, mãos menores: ficam bem em FOV 75).
const ESCALA_DIST := 1.45
## Mão em 1ª pessoa um pouco menor que a do corpo (fica perto da câmera).
const FATOR_RAIO := 0.85
const OMBRO := Vector3(0.2, -0.27, 0.05)
## Mãos em mola (passam de leve do alvo e assentam) e balanço contrário ao movimento (inércia):
## metros de atraso por m/s de velocidade (no espaço dos olhos) e o atraso máximo.
const AMORT_MOLA := 0.7
const FATOR_MOLA := 1.1
const PASSO_MOLA := 1.0 / 120.0
const INERCIA_POR_MS := 0.012
const INERCIA_MAX := 0.06
## Balanço da corrida: passos por metro (fase acompanha a velocidade) e amplitude (m).
const PASSOS_POR_METRO := 0.75
const BALANCO_CORRIDA := 0.05

var esqueleto: Skeleton3D
var malha: MeshInstance3D
var oclusores: Array[MeshInstance3D] = []

var _skin: Skin
var _raio := 0.075
var _maos := [Vector3.ZERO, Vector3.ZERO]
var _cotovelo_dir := [Vector3.DOWN, Vector3.DOWN]
var _antebraco := 0.0
var _primeiro := true
var _tempo := 0.0
var _v_maos := [Vector3.ZERO, Vector3.ZERO]
var _fase_corrida := 0.0
var _inercia := Vector3.ZERO


## altura = altura do atleta (o tamanho da mão acompanha o do corpo).
func configurar(ap: AparenciaAtleta, altura := 1.8) -> void:
	for f in get_children():
		f.queue_free()
	oclusores.clear()
	_raio = altura * CorpoAtleta.F_RAIO_MAO * FATOR_RAIO
	esqueleto = Skeleton3D.new()
	add_child(esqueleto)
	_skin = Skin.new()
	for i in 4:
		esqueleto.add_bone(Osso.keys()[i].to_lower())
		esqueleto.set_bone_rest(i, Transform3D.IDENTITY)
		_skin.add_bind(i, Transform3D.IDENTITY)
	var c := CorpoAtleta.Construtor.new()
	for i in 2:
		c.elipsoide(Vector3.ZERO, Vector3.ONE * _raio, 12, 8, ap.cor_pele.darkened(0.05), Osso.MAO_E + i)
		# Antebraço em repouso: do punho (origem) para +Z (cotovelo).
		var xf := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
		c.torno([Vector3(ANTEBRACO + RAIO_COTOVELO * 0.8, 0.0, 0.0), Vector3(ANTEBRACO, RAIO_COTOVELO, RAIO_COTOVELO), Vector3(ANTEBRACO * 0.5, 0.036, 0.034),
			Vector3(0.0, RAIO_PUNHO, RAIO_PUNHO)], 10, xf, ap.cor_pele.darkened(0.12), Osso.ANTEBRACO_E + i)
	malha = MeshInstance3D.new()
	malha.mesh = c.finalizar()
	malha.skin = _skin
	malha.layers = 1
	malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	malha.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	var m := CorpoAtleta.criar_material(ap, altura)
	m.set_shader_parameter("nivel_luz", 0.48)
	m.set_shader_parameter("nivel_meio", 0.42)
	malha.material_override = m
	esqueleto.add_child(malha)
	malha.skeleton = NodePath("..")
	var cont := CorpoAtleta.adicionar_contorno(malha, esqueleto)
	(cont.material_override as ShaderMaterial).set_shader_parameter("espessura_max_mundo", 0.006)
	_primeiro = true


func criar_oclusores() -> void:
	if malha == null:
		return
	var o := Bola.criar_oclusor(malha)
	o.skin = _skin
	o.skeleton = o.get_path_to(esqueleto)
	o.custom_aabb = malha.custom_aabb
	oclusores.append(o)


func aplicar_pose(pose: Pose, dt: float) -> void:
	if esqueleto == null:
		return
	_tempo += dt
	var rapidez := Vector2(pose.velocidade.x, pose.velocidade.z).length()
	_fase_corrida = wrapf(_fase_corrida + TAU * PASSOS_POR_METRO * maxf(rapidez, 1.0) * dt, 0.0, TAU)
	# Inércia: as mãos ficam um pouco para trás do movimento do corpo (no espaço dos olhos).
	var v_local := Vector3.ZERO
	if is_inside_tree():
		v_local = global_transform.basis.orthonormalized().inverse() * pose.velocidade
	var alvo_inercia := (-v_local * INERCIA_POR_MS).limit_length(INERCIA_MAX)
	_inercia = _inercia.lerp(alvo_inercia, 1.0 if _primeiro else 1.0 - exp(-RIGIDEZ * dt))
	var s := 1.0 if pose.destro else -1.0
	var p := clampf(pose.progresso, 0.0, 1.0)
	var d := 1 if s > 0.0 else 0
	var nd := 1 - d
	var alvo := [Vector3(-0.26, -0.37, -0.42), Vector3(0.26, -0.37, -0.42)]
	var antebraco := 0.0
	var rigidez := RIGIDEZ
	var cot_padrao := func(i: int) -> Vector3:
		var si := -1.0 if i == 0 else 1.0
		return Vector3(si * 0.5, -0.8, 0.45).normalized()
	var cot := [cot_padrao.call(0), cot_padrao.call(1)]
	match pose.estado:
		Pose.Estado.PRONTO, Pose.Estado.DESLOCAMENTO:
			alvo = [Vector3(-0.22, -0.36, -0.42), Vector3(0.22, -0.36, -0.42)]
			for i in 2:
				alvo[i].y += sin(_tempo * 2.2) * 0.004
		Pose.Estado.CORRENDO, Pose.Estado.PASSADA:
			var b := sin(_fase_corrida) * BALANCO_CORRIDA
			alvo = [Vector3(-0.27, -0.42 + b, -0.38), Vector3(0.27, -0.42 - b, -0.38)]
			if pose.estado == Pose.Estado.PASSADA:
				for i in 2:
					alvo[i] = (alvo[i] as Vector3).lerp(Vector3((alvo[i] as Vector3).x * 1.3, -0.6, -0.1), p)
		Pose.Estado.CARREGANDO_SALTO:
			alvo = [Vector3(-0.3, -0.55, -0.2), Vector3(0.3, -0.55, -0.2)]
		Pose.Estado.MANCHETE:
			antebraco = 1.0
			# Plataforma: começa baixa e aberta, une as mãos e sobe com o impulso das pernas; afunda ao absorver.
			var une := smoothstep(0.0, 0.3, p)
			var sobe := smoothstep(0.1, 0.5, p) - 0.4 * smoothstep(0.65, 1.0, p)
			var sep := lerpf(0.14, 0.04, une)
			alvo = [Vector3(-sep, -0.3 + 0.11 * sobe, -0.4 - 0.04 * sobe), Vector3(sep, -0.3 + 0.11 * sobe, -0.4 - 0.04 * sobe)]
			cot = [Vector3(-0.45, -0.6, 0.65).normalized(), Vector3(0.45, -0.6, 0.65).normalized()]
		Pose.Estado.TOQUE:
			antebraco = 1.0
			# Mãos sobem em triângulo e estendem para a bola; no fim seguem para cima/frente.
			var ext := smoothstep(0.1, 0.5, p)
			var sep_t := lerpf(0.11, 0.075, smoothstep(0.0, 0.3, p))
			alvo = [Vector3(-sep_t, 0.12 + 0.09 * ext, -0.34 - 0.06 * ext), Vector3(sep_t, 0.12 + 0.09 * ext, -0.34 - 0.06 * ext)]
			cot = [Vector3(-0.6, -0.75, 0.35).normalized(), Vector3(0.6, -0.75, 0.35).normalized()]
		Pose.Estado.SALTO_BLOQUEIO:
			antebraco = 1.0
			alvo = [Vector3(-0.22, 0.24, -0.46), Vector3(0.22, 0.24, -0.46)]
			cot = [Vector3(-0.3, -0.9, 0.3).normalized(), Vector3(0.3, -0.9, 0.3).normalized()]
		Pose.Estado.SALTO_ATAQUE, Pose.Estado.SAQUE_LANCAMENTO:
			antebraco = 1.0
			var u := 1.0 if pose.estado == Pose.Estado.SALTO_ATAQUE else smoothstep(0.0, 1.0, p)
			alvo[d] = Vector3(s * 0.3, -0.15, -0.3).lerp(Vector3(s * 0.33, 0.26, -0.24), u)
			alvo[nd] = Vector3(-s * 0.08, -0.28, -0.45).lerp(Vector3(-s * 0.14, 0.17, -0.5), u)
			cot[d] = Vector3(s * 0.6, -0.4, 0.7).normalized()
		Pose.Estado.BATIDA, Pose.Estado.SAQUE_BATIDA:
			antebraco = 1.0
			rigidez = RIGIDEZ_RAPIDA
			var armada := Vector3(s * 0.33, 0.26, -0.24)
			var contato := Vector3(s * 0.06, 0.08, -0.55)
			var fim := Vector3(-s * 0.12, -0.42, -0.4)
			if p < 0.35:
				alvo[d] = armada.lerp(contato, smoothstep(0.0, 1.0, p / 0.35))
			else:
				alvo[d] = contato.lerp(fim, smoothstep(0.0, 1.0, (p - 0.35) / 0.65))
			alvo[nd] = Vector3(-s * 0.14, 0.17, -0.5).lerp(Vector3(-s * 0.2, -0.42, -0.35), smoothstep(0.0, 0.5, p))
			cot[d] = Vector3(s * 0.55, -0.5, 0.65).normalized()
		Pose.Estado.SAQUE_POR_BAIXO:
			antebraco = 1.0
			rigidez = RIGIDEZ_RAPIDA
			var ang := lerpf(1.0, -1.2, p)
			alvo[d] = Vector3(s * 0.12, -0.3 - 0.25 * cos(ang), -0.25 + 0.4 * sin(ang))
			alvo[nd] = Vector3(-s * 0.06, -0.3, -0.45).lerp(Vector3(-s * 0.28, -0.45, -0.3), smoothstep(0.4, 0.7, p))
		Pose.Estado.PEIXINHO:
			antebraco = 1.0
			rigidez = RIGIDEZ_RAPIDA
			alvo = [Vector3(-0.14, -0.06, -0.6), Vector3(0.14, -0.06, -0.6)]
			cot = [Vector3(-0.3, -0.5, 0.8).normalized(), Vector3(0.3, -0.5, 0.8).normalized()]
		Pose.Estado.CAIDO:
			alvo = [Vector3(-0.25, -0.42, -0.35), Vector3(0.25, -0.42, -0.35)]
		Pose.Estado.LAMENTAR:
			alvo = [Vector3(-0.24, -0.5 + sin(_tempo * 1.2) * 0.01, -0.25), Vector3(0.24, -0.5 + sin(_tempo * 1.2) * 0.01, -0.25)]
		Pose.Estado.COMEMORAR:
			antebraco = 1.0
			var pulo := absf(sin(_tempo * 7.0)) * 0.04
			alvo = [Vector3(-0.26, 0.2 + pulo, -0.42), Vector3(0.26, 0.2 + pulo, -0.42)]
	for i in 2:
		alvo[i] = (alvo[i] as Vector3) * ESCALA_DIST
	# Ponto de contato pedido pela lógica (mundo -> espaço dos olhos), se estiver ao alcance.
	if pose.usar_alvo_maos and is_inside_tree():
		var pt := to_local(pose.alvo_maos)
		match pose.estado:
			Pose.Estado.MANCHETE, Pose.Estado.TOQUE, Pose.Estado.SALTO_BLOQUEIO, Pose.Estado.PEIXINHO:
				var meia := (alvo[1] as Vector3).x - (alvo[0] as Vector3).x
				alvo[0] = pt - Vector3(meia * 0.5, 0, 0)
				alvo[1] = pt + Vector3(meia * 0.5, 0, 0)
			Pose.Estado.BATIDA, Pose.Estado.SAQUE_BATIDA, Pose.Estado.SAQUE_POR_BAIXO:
				var w := 1.0 - smoothstep(0.0, 0.3, absf(p - 0.35))
				alvo[d] = (alvo[d] as Vector3).lerp(pt, w)
	var k := 1.0 if _primeiro else 1.0 - exp(-rigidez * dt)
	var w := rigidez * FATOR_MOLA
	_antebraco = lerpf(_antebraco, antebraco, 1.0 if _primeiro else 1.0 - exp(-RIGIDEZ * dt))
	for i in 2:
		var si := -1.0 if i == 0 else 1.0
		var ombro := Vector3(si * OMBRO.x, OMBRO.y, OMBRO.z)
		var a: Vector3 = alvo[i]
		a = ombro + (a - ombro).limit_length(ALCANCE)
		# Inércia só fora do contato (quando a lógica pede um ponto exato, a mão vai nele).
		if not pose.usar_alvo_maos:
			a += _inercia
		_mola_mao(i, a, w, dt)
		_cotovelo_dir[i] = (_cotovelo_dir[i] as Vector3).slerp(cot[i], k)
		esqueleto.set_bone_pose_position(Osso.MAO_E + i, _maos[i])
		# Antebraço: do punho em direção ao cotovelo (some encolhendo quando não é usado).
		var z: Vector3 = (_cotovelo_dir[i] as Vector3).normalized()
		var x := Vector3.UP.cross(z)
		if x.length() < 0.01:
			x = Vector3.RIGHT
		x = x.normalized()
		var y := z.cross(x)
		var esc := maxf(_antebraco, 0.001)
		var b := Basis(x, y, z)
		esqueleto.set_bone_pose_position(Osso.ANTEBRACO_E + i, _maos[i] as Vector3 + z * _raio * 0.4)
		esqueleto.set_bone_pose_rotation(Osso.ANTEBRACO_E + i, b.get_rotation_quaternion())
		esqueleto.set_bone_pose_scale(Osso.ANTEBRACO_E + i, Vector3.ONE * esc)
	_primeiro = false


## Move a mão `i` até `alvo` como mola amortecida (subpassos fixos, estável em quadro lento).
func _mola_mao(i: int, alvo: Vector3, w: float, dt: float) -> void:
	if _primeiro:
		_maos[i] = alvo
		_v_maos[i] = Vector3.ZERO
		return
	var x: Vector3 = _maos[i]
	var v: Vector3 = _v_maos[i]
	var n := ceili(dt / PASSO_MOLA)
	if n > 0:
		var h := dt / n
		for j in n:
			v += ((alvo - x) * (w * w) - v * (2.0 * AMORT_MOLA * w)) * h
			x += v * h
	_maos[i] = x
	_v_maos[i] = v


## Posição global do centro de uma mão.
func ponto_mao(direita: bool) -> Vector3:
	var m: Vector3 = _maos[1 if direita else 0]
	return to_global(m) if is_inside_tree() else m
