## Corpo visual de um atleta (estilo "boneco de brinquedo"): cabeça grande com rosto simples,
## cabelo low-poly, tronco arredondado com número, short, joelheiras, meias, tênis e MÃOS FLUTUANTES
## (sem braços). Contorno escuro (casca invertida) e luz toon em faixas.
##
## Tudo vira UMA malha com esqueleto (cada parte presa a um osso, peso 1): 1 draw call de cor +
## 1 do contorno (+ sombra e oclusor da bola). A animação é procedural: aplicar_pose() a cada quadro.
##
## Medidas de jogo respeitadas (ConfigAtleta): altura total, altura dos olhos e alcance em pé
## (topo da mão com o braço esticado para cima = alcance_em_pe()). No salto o nó inteiro sobe.
## O nó olha para -Z; pés em y=0 do nó; direita do atleta = +X.
##
## API de reações (chamar quando quiser, a qualquer momento; só age de verdade com o atleta
## parado/em deslocamento, ações em andamento têm prioridade no corpo, mas a EXPRESSÃO sempre vale):
##   corpo.comemorar(duracao := 2.5)  -> pulinho, braços para cima, sorriso aberto
##   corpo.lamentar(duracao := 2.5)   -> cabeça baixa, ombros caídos, boca para baixo
##   corpo.reagir(CorpoAtleta.Reacao.BOM_PASSE | ERRO | SUSTO, duracao := -1.0)  -> só o rosto
##   corpo.limpar_reacao()            -> volta ao normal
##   corpo.reacao_atual() -> Reacao
## O rosto muda sozinho conforme a pose (esforço no ataque/salto, 'o' no saque, foco na manchete…),
## os olhos seguem `pose.olhar_para`, piscam sozinhos e o corpo respira/balança parado.
class_name CorpoAtleta
extends Node3D

enum Osso { QUADRIL, TRONCO, CABECA, COXA_E, COXA_D, CANELA_E, CANELA_D, PE_E, PE_D, MAO_E, MAO_D }
const NOMES_OSSOS := ["quadril", "tronco", "cabeca", "coxa_e", "coxa_d", "canela_e", "canela_d",
	"pe_e", "pe_d", "mao_e", "mao_d"]

# ---- Proporções (fração da altura) — estilizadas, mas as medidas de jogo saem de ConfigAtleta ----
const F_QUADRIL := 0.49        # pivô da pelve
const F_CINTURA := 0.50        # pivô do tronco
const F_ARTIC_QUADRIL := 0.47  # articulação do quadril (topo da coxa)
const F_JOELHO := 0.27
const F_TORNOZELO := 0.045
const F_LARG_QUADRIL := 0.055
const F_PESCOCO := 0.815
const F_OMBRO := Vector2(0.12, 0.765)
const F_CABECA_CENTRO := 0.90
const F_CABECA_RAIO := Vector3(0.080, 0.088, 0.082)
const F_RAIO_MAO := 0.042
## Tamanho da tela de desenho do rosto (raio médio da cabeça) e do tronco.
const F_TELA_ROSTO := 0.085
const F_TELA_TRONCO := 0.13
const F_TELA_TRONCO_Y := 0.64

## Reações pontuais (rosto e, para COMEMORAR/LAMENTAR, também o corpo).
enum Reacao { NENHUMA, COMEMORAR, LAMENTAR, BOM_PASSE, ERRO, SUSTO }
const DURACAO_REACAO := 2.5
const DURACAO_REACAO_ROSTO := 1.0
## Piscada: intervalo aleatório (s) e duração (s).
const PISCADA_INTERVALO := Vector2(2.0, 5.5)
const PISCADA_DURACAO := 0.14
const RIGIDEZ_ROSTO := 16.0
## Quanto o olho desliza (0–1) por radiano de diferença entre a cabeça e o alvo.
const GANHO_OLHAR := 1.6
## Impacto da aterrissagem: pelve desce (fração da altura) e tronco inclina, decaindo em 1/TEMPO s.
const IMPACTO_PELVE := 0.075
const IMPACTO_INCL := 0.14
const IMPACTO_TEMPO := 0.22
const ALTURA_NO_AR := 0.06
## Índices do vetor de expressão: abertura do olho, inclinação/altura da sobrancelha, curva da boca,
## boca aberta, largura da boca, olho feliz (arco).
const EX_ABRE := 0
const EX_SOBR_INCL := 1
const EX_SOBR_ALT := 2
const EX_CURVA := 3
const EX_ABERTA := 4
const EX_LARG := 5
const EX_FELIZ := 6

const COR_JOELHEIRA := Color("2a2e3d")
const COR_SOLA := Color("ebe7de")
const COR_CONTORNO := Color("121624")

# ---- Animação ----
const RIGIDEZ := 10.0
const RIGIDEZ_RAPIDA := 28.0
const RIGIDEZ_PES := 26.0
const RIGIDEZ_CABECA := 8.0
const LIMITE_YAW_CABECA := 1.25
const LIMITE_PITCH_CABECA := Vector2(-0.7, 0.95)

@export_group("Prévia (cena de teste)")
@export var atleta: ConfigAtleta
@export var aparencia: AparenciaAtleta
@export var previa := false
@export var previa_estado: Pose.Estado = Pose.Estado.PRONTO
@export_range(0.0, 1.0) var previa_progresso := 0.0
@export var previa_velocidade := Vector3.ZERO
@export var previa_olhar := Vector3.ZERO
@export var previa_alvo_maos := Vector3.ZERO
@export var previa_usar_alvo := false
@export var previa_destro := true

var esqueleto: Skeleton3D
var malha: MeshInstance3D
var material: ShaderMaterial
var contorno: MeshInstance3D
var oclusores: Array[MeshInstance3D] = []

var _h := 1.8
var _braco := 0.7
var _raio_mao := 0.075
var _skin: Skin
var _pose_previa := Pose.new()
var _primeiro := true
var _tempo := 0.0
var _fase := 0.0

# Pivôs em repouso (espaço do corpo).
var _p_quadril := Vector3.ZERO
var _p_cintura := Vector3.ZERO
var _p_pescoco := Vector3.ZERO
var _p_artic := [Vector3.ZERO, Vector3.ZERO]
var _p_joelho := [Vector3.ZERO, Vector3.ZERO]
var _p_tornozelo := [Vector3.ZERO, Vector3.ZERO]
var _p_mao := [Vector3.ZERO, Vector3.ZERO]
var _p_ombro := [Vector3.ZERO, Vector3.ZERO]

# Estado animado (atual) e alvo de cada parâmetro.
var _incl := 0.0
var _a_incl := 0.0
var _torcao := 0.0
var _a_torcao := 0.0
var _rolagem := 0.0
var _a_rolagem := 0.0
var _pelve := Vector3.ZERO
var _a_pelve := Vector3.ZERO
var _pelve_yaw := 0.0
var _a_pelve_yaw := 0.0
var _corpo_ang := 0.0
var _a_corpo_ang := 0.0
var _corpo_desl := Vector3.ZERO
var _a_corpo_desl := Vector3.ZERO
var _pes := [Vector3.ZERO, Vector3.ZERO]
var _a_pes := [Vector3.ZERO, Vector3.ZERO]
var _pe_ang := [0.0, 0.0]
var _a_pe_ang := [0.0, 0.0]
var _maos := [Vector3.ZERO, Vector3.ZERO]
var _a_maos_tronco := [Vector3.ZERO, Vector3.ZERO]
var _cab_yaw := 0.0
var _cab_pitch := 0.0
var _rigidez := RIGIDEZ
var _rigidez_maos := RIGIDEZ
var _a_cab_vies := 0.0
var _cab_vies := 0.0
var _reacao := Reacao.NENHUMA
var _t_reacao := 0.0
var _expr := [1.0, 0.0, 0.0, 0.3, 0.0, 1.0, 0.0]
var _olho_dir := Vector2.ZERO
var _t_piscar := 3.0
var _piscando := 0.0
var _no_ar_antes := false
var _impacto := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if esqueleto == null and atleta != null and aparencia != null:
		configurar(atleta, aparencia)
	set_process(previa)


func _process(delta: float) -> void:
	if not previa or esqueleto == null:
		return
	var p := _pose_previa
	p.estado = previa_estado
	p.progresso = previa_progresso
	p.velocidade = global_transform.basis * previa_velocidade
	p.olhar_para = previa_olhar
	p.alvo_maos = previa_alvo_maos
	p.usar_alvo_maos = previa_usar_alvo
	p.destro = previa_destro
	aplicar_pose(p, delta)


## Monta o esqueleto e a malha do atleta. Pode ser chamado de novo para trocar aparência/altura.
func configurar(cfg: ConfigAtleta, ap: AparenciaAtleta) -> void:
	atleta = cfg
	aparencia = ap
	for f in get_children():
		f.queue_free()
	oclusores.clear()
	_h = cfg.altura
	var h := _h
	_raio_mao = h * F_RAIO_MAO
	_p_quadril = Vector3(0, h * F_QUADRIL, 0)
	_p_cintura = Vector3(0, h * F_CINTURA, 0)
	_p_pescoco = Vector3(0, h * F_PESCOCO, 0)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_p_artic[i] = Vector3(s * h * F_LARG_QUADRIL, h * F_ARTIC_QUADRIL, 0)
		_p_joelho[i] = Vector3(s * h * F_LARG_QUADRIL, h * F_JOELHO, 0)
		_p_tornozelo[i] = Vector3(s * h * F_LARG_QUADRIL, h * F_TORNOZELO, 0)
		_p_mao[i] = Vector3(s * h * 0.2, h * 0.47, -h * 0.02)
		_p_ombro[i] = Vector3(s * h * F_OMBRO.x, h * F_OMBRO.y, 0)
	# Braço "virtual": com a mão esticada para cima (x = 0,08 h), o topo da mão = alcance em pé.
	var topo := Vector3(h * 0.08, cfg.alcance_em_pe() - _raio_mao, 0)
	_braco = (topo - _p_ombro[1]).length()

	esqueleto = Skeleton3D.new()
	esqueleto.name = "Esqueleto"
	add_child(esqueleto)
	_skin = Skin.new()
	for i in NOMES_OSSOS.size():
		esqueleto.add_bone(NOMES_OSSOS[i])
		esqueleto.set_bone_rest(i, Transform3D.IDENTITY)
		_skin.add_bind(i, Transform3D.IDENTITY)

	var c := Construtor.new()
	_montar(c, cfg, ap)
	malha = MeshInstance3D.new()
	malha.name = "Malha"
	malha.mesh = c.finalizar()
	malha.skin = _skin
	malha.layers = 1
	malha.custom_aabb = AABB(Vector3(-h, -h * 0.3, -h * 1.6), Vector3(h * 2.0, h * 1.9, h * 3.2))
	material = criar_material(ap, h)
	malha.material_override = material
	esqueleto.add_child(malha)
	malha.skeleton = NodePath("..")
	contorno = adicionar_contorno(malha, esqueleto)
	_primeiro = true
	_rng.seed = hash(str(get_instance_id()))
	_tempo = _rng.randf() * 20.0  # cada atleta respira/pisca em fase diferente
	_t_piscar = _rng.randf_range(PISCADA_INTERVALO.x, PISCADA_INTERVALO.y)
	aplicar_pose(_pose_previa, 0.0)


## Material toon. Compartilhado com as mãos em 1ª pessoa.
static func criar_material(ap: AparenciaAtleta, h: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/toon_atleta.gdshader")
	m.set_shader_parameter("numero", ap.numero)
	m.set_shader_parameter("cor_numero", ap.cor_detalhe)
	m.set_shader_parameter("y_olhos", (h * 0.92 - h * F_CABECA_CENTRO) / (h * F_TELA_ROSTO))
	return m


## Contorno: cópia da malha com o shader de casca invertida (irmã da malha, mesmo esqueleto).
## (next_pass não acompanha o esqueleto no renderer Compatibility, por isso é um nó separado.)
static func adicionar_contorno(origem: MeshInstance3D, esqueleto_alvo: Skeleton3D) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/contorno_atleta.gdshader")
	mat.set_shader_parameter("cor", COR_CONTORNO)
	var o := MeshInstance3D.new()
	o.name = "Contorno"
	o.mesh = origem.mesh
	o.skin = origem.skin
	o.material_override = mat
	o.layers = origem.layers
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.custom_aabb = origem.custom_aabb
	esqueleto_alvo.add_child(o)
	o.skeleton = NodePath("..")
	return o


## Oclusores para a bola sumir atrás do corpo (cópia que só escreve profundidade).
func criar_oclusores() -> void:
	if malha == null:
		return
	var o := Bola.criar_oclusor(malha)
	o.skin = _skin
	o.skeleton = o.get_path_to(esqueleto)
	o.custom_aabb = malha.custom_aabb
	oclusores.append(o)


## Posição global do centro de uma mão.
func ponto_mao(direita: bool) -> Vector3:
	var m: Vector3 = _maos[1 if direita else 0]
	return to_global(m) if is_inside_tree() else m


## Comemoração de ponto (corpo + rosto).
func comemorar(duracao := DURACAO_REACAO) -> void:
	reagir(Reacao.COMEMORAR, duracao)


## Lamento de ponto perdido (corpo + rosto).
func lamentar(duracao := DURACAO_REACAO) -> void:
	reagir(Reacao.LAMENTAR, duracao)


## Dispara uma reação. duracao < 0 usa o padrão (2,5 s corpo; 1 s só rosto).
func reagir(r: Reacao, duracao := -1.0) -> void:
	_reacao = r
	if r == Reacao.NENHUMA:
		_t_reacao = 0.0
		return
	var corporal := r == Reacao.COMEMORAR or r == Reacao.LAMENTAR
	_t_reacao = duracao if duracao >= 0.0 else (DURACAO_REACAO if corporal else DURACAO_REACAO_ROSTO)


func limpar_reacao() -> void:
	reagir(Reacao.NENHUMA)


func reacao_atual() -> Reacao:
	return _reacao if _t_reacao > 0.0 else Reacao.NENHUMA


## Giro atual da cabeça em relação ao tronco (rad, + = para a esquerda do atleta).
func yaw_cabeca() -> float:
	return _cab_yaw


# =====================================================================
# Montagem da malha
# =====================================================================

func _montar(c: Construtor, cfg: ConfigAtleta, ap: AparenciaAtleta) -> void:
	var h := cfg.altura
	var pele := ap.cor_pele
	var camisa := ap.cor_camiseta
	var det := ap.cor_detalhe
	var tela_tronco := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE / (h * F_TELA_TRONCO)),
		Vector3(0, -F_TELA_TRONCO_Y / F_TELA_TRONCO, 0))
	# --- Tronco (camisa com faixas laterais e gola) ---
	var perfil_tronco := _perfil(h, [
		[0.812, 0.0, 0.0], [0.806, 0.055, 0.04], [0.795, 0.105, 0.065], [0.775, 0.132, 0.078],
		[0.745, 0.142, 0.084], [0.69, 0.138, 0.086], [0.62, 0.126, 0.082], [0.55, 0.118, 0.078],
		[0.47, 0.114, 0.075]])
	c.torno(perfil_tronco, 16, Transform3D.IDENTITY, func(t: float, p: Vector3) -> Color:
		if p.y > h * 0.80:
			return det
		if absf(sin(t)) > 0.93:
			return det
		return camisa, Osso.TRONCO, 2, tela_tronco)
	# Pescoço
	c.torno(_perfil(h, [[0.845, 0.03, 0.03], [0.79, 0.033, 0.033]]), 8, Transform3D.IDENTITY,
		pele, Osso.TRONCO)
	# --- Short (pelve) ---
	c.torno(_perfil(h, [[0.53, 0.117, 0.077], [0.50, 0.124, 0.083], [0.45, 0.125, 0.085],
		[0.41, 0.112, 0.078], [0.395, 0.0, 0.0]]), 14, Transform3D.IDENTITY,
		func(t: float, _p: Vector3) -> Color: return det if absf(sin(t)) > 0.95 else ap.cor_short,
		Osso.QUADRIL)
	var topo_meia := h * (0.235 if ap.meias_longas else 0.125)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var x := s * h * F_LARG_QUADRIL
		# Perna do short (presa à coxa) com barra colorida.
		var xf_short := Transform3D(Basis.IDENTITY, Vector3(s * h * 0.062, 0, 0))
		c.torno(_perfil(h, [[0.475, 0.06, 0.062], [0.43, 0.064, 0.066], [0.39, 0.061, 0.063],
			[0.375, 0.059, 0.061], [0.37, 0.0, 0.0]]), 10, xf_short,
			func(_t: float, p: Vector3) -> Color: return det if p.y < h * 0.385 else ap.cor_short,
			Osso.COXA_E + i)
		# Coxa
		var xf := Transform3D(Basis.IDENTITY, Vector3(x, 0, 0))
		c.torno(_perfil(h, [[0.40, 0.03, 0.03], [0.33, 0.029, 0.03], [0.275, 0.025, 0.026]]), 8, xf,
			pele, Osso.COXA_E + i)
		# Canela com meia
		c.torno(_perfil(h, [[0.29, 0.025, 0.026], [0.24, 0.027, 0.029], [0.19, 0.027, 0.03],
			[0.13, 0.021, 0.022], [0.07, 0.019, 0.02], [0.045, 0.019, 0.02], [0.035, 0.0, 0.0]]), 8, xf,
			func(_t: float, p: Vector3) -> Color:
				if p.y < topo_meia - h * 0.012:
					return ap.cor_meia
				if p.y < topo_meia:
					return det
				return pele, Osso.CANELA_E + i)
		if ap.joelheiras:
			c.elipsoide(Vector3(x, h * 0.268, -h * 0.008), Vector3(0.034, 0.04, 0.033) * h, 8, 6,
				COR_JOELHEIRA, Osso.CANELA_E + i)
		# Tênis (base achatada, sola clara)
		var base := 0.0
		c.elipsoide(Vector3(s * h * 0.057, h * 0.032, -h * 0.03), Vector3(0.04, 0.036, 0.078) * h, 10, 7,
			func(_d: Vector3, p: Vector3) -> Color: return COR_SOLA if p.y < h * 0.016 else ap.cor_tenis,
			Osso.PE_E + i, 0, Transform3D.IDENTITY, Callable(), base)
		# Mão flutuante
		c.elipsoide(_p_mao[i], Vector3.ONE * _raio_mao, 10, 7, pele, Osso.MAO_E + i)
	_montar_cabeca(c, h, ap)


func _montar_cabeca(c: Construtor, h: float, ap: AparenciaAtleta) -> void:
	var centro := Vector3(0, h * F_CABECA_CENTRO, -h * 0.004)
	var raio := F_CABECA_RAIO * h
	var tela := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE / (h * F_TELA_ROSTO)), -centro / (h * F_TELA_ROSTO))
	c.elipsoide(centro, raio, 14, 10, ap.cor_pele, Osso.CABECA, 1, tela)
	for s in [-1.0, 1.0]:
		c.elipsoide(centro + Vector3(s * raio.x * 0.97, -raio.y * 0.1, raio.z * 0.08),
			Vector3(0.016, 0.024, 0.014) * h, 6, 4, ap.cor_pele, Osso.CABECA)
	var estilo := ap.estilo_cabelo
	var nu := 18
	var nv := 12
	var k_fn: Callable
	match estilo:
		1:  # espetado: vértices alternados empurrados para fora = pontas grandes
			nu = 10
			nv = 7
			k_fn = func(t: float, f: float) -> float:
				var i := roundi(f / (PI / 7.0))
				var j := roundi(t / (TAU / 10.0))
				var ponta := 0.0
				if i >= 1 and i <= 4 and (i + j) % 2 == 0:
					ponta = 0.72 - 0.08 * i
				elif i == 0:
					ponta = 0.35
				return _cabelo_k(t, f, 1.07 + ponta, 0.0)
		2:  # cacheado: volume com caracóis
			nu = 20
			nv = 13
			k_fn = func(t: float, f: float) -> float:
				var bolha := absf(sin(t * 6.0) * sin(f * 8.0))
				return _cabelo_k(t, f, 1.17 + 0.09 * bolha, 0.12)
		3:  # rabo de cavalo: liso rente
			k_fn = func(t: float, f: float) -> float: return _cabelo_k(t, f, 1.065, 0.0)
		4:  # raspado
			k_fn = func(t: float, f: float) -> float: return _cabelo_k(t, f, 1.03, 0.05)
		_:  # curto com franja picotada
			k_fn = func(t: float, f: float) -> float:
				var franja := maxf(0.0, cos(t * 9.0)) * 0.06
				return _cabelo_k(t, f, 1.085 + franja * (1.0 - f / PI), -0.02)
	var cor_cab := ap.cor_cabelo
	if estilo == 4:
		cor_cab = ap.cor_cabelo.lerp(ap.cor_pele, 0.35)
	c.elipsoide(centro, raio, nu, nv, cor_cab, Osso.CABECA, 0, Transform3D.IDENTITY, k_fn)
	if estilo == 3:
		# Rabo de cavalo preso atrás, caindo e com o prendedor na cor do time.
		var b := Basis(Vector3.RIGHT, -0.5)
		c.elipsoide(centro + Vector3(0, raio.y * 0.35, raio.z * 1.02), Vector3(0.03, 0.03, 0.03) * h, 6, 4,
			ap.cor_detalhe, Osso.CABECA)
		c.elipsoide(centro + Vector3(0, -raio.y * 0.15, raio.z * 1.25), Vector3(0.04, 0.085, 0.04) * h, 8, 6,
			ap.cor_cabelo, Osso.CABECA, 0, Transform3D.IDENTITY, Callable(), -INF, b)


## Fator de raio do cabelo: fora da linha do cabelo (rosto) a casca entra na cabeça e some.
## t = ângulo em volta (0 = frente), f = ângulo do topo (0) até embaixo (PI). `desce` baixa a linha.
func _cabelo_k(t: float, f: float, k: float, desce: float) -> float:
	var elev := PI * 0.5 - f
	var lado := absf(wrapf(t, -PI, PI)) / PI
	var linha := 0.62 - desce - 1.2 * smoothstep(0.22, 0.9, lado)
	return k if elev > linha else 0.9


func _perfil(h: float, pts: Array) -> Array:
	var r := []
	for p: Array in pts:
		r.append(Vector3(p[0] * h, p[1] * h, p[2] * h))
	return r


# =====================================================================
# Animação
# =====================================================================

## Chamado a cada quadro pela lógica: anima suavemente o corpo até a pose pedida.
func aplicar_pose(pose: Pose, dt: float) -> void:
	if esqueleto == null:
		return
	_tempo += dt
	if _t_reacao > 0.0:
		_t_reacao = maxf(0.0, _t_reacao - dt)
		if _t_reacao == 0.0:
			_reacao = Reacao.NENHUMA
	_atualizar_impacto(dt)
	_calcular_alvos(pose, dt)
	var a := 1.0 if _primeiro else 1.0 - exp(-_rigidez * dt)
	var ap := 1.0 if _primeiro else 1.0 - exp(-RIGIDEZ_PES * dt)
	_incl = lerpf(_incl, _a_incl, a)
	_torcao = lerpf(_torcao, _a_torcao, a)
	_rolagem = lerpf(_rolagem, _a_rolagem, a)
	_pelve = _pelve.lerp(_a_pelve, a)
	_pelve_yaw = lerpf(_pelve_yaw, _a_pelve_yaw, a)
	_corpo_ang = lerpf(_corpo_ang, _a_corpo_ang, a)
	_corpo_desl = _corpo_desl.lerp(_a_corpo_desl, a)
	for i in 2:
		_pes[i] = (_pes[i] as Vector3).lerp(_a_pes[i], ap)
		_pe_ang[i] = lerpf(_pe_ang[i], _a_pe_ang[i], ap)

	var h := _h
	# Rotação do corpo inteiro (peixinho/caído) em volta da pelve.
	var rot := Transform3D(Basis(Vector3.RIGHT, -_corpo_ang), Vector3.ZERO)
	var corpo := Transform3D(Basis.IDENTITY, _p_quadril + _corpo_desl) * rot * Transform3D(Basis.IDENTITY, -_p_quadril)
	# Pelve
	var bp := Basis(Vector3.UP, _pelve_yaw) * Basis(Vector3.RIGHT, -_incl * 0.3)
	var t_pelve := Transform3D(bp, _p_quadril + _pelve - bp * _p_quadril)
	# Tronco (inclinação, torção e rolagem em volta da cintura)
	var cintura := t_pelve * _p_cintura
	var bt := bp * Basis.from_euler(Vector3(-_incl * 0.7, _torcao, _rolagem))
	var t_tronco := Transform3D(bt, cintura - bt * _p_cintura)
	_definir(Osso.QUADRIL, corpo * t_pelve)
	_definir(Osso.TRONCO, corpo * t_tronco)
	# Pernas (IK de 2 ossos, joelho para frente)
	var l1 := h * (F_ARTIC_QUADRIL - F_JOELHO)
	var l2 := h * (F_JOELHO - F_TORNOZELO)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var quad := t_pelve * (_p_artic[i] as Vector3)
		var pe: Vector3 = _pes[i]
		var polo := bp * Vector3(s * 0.12, 0.0, -1.0)
		var joelho := _ik(quad, pe, l1, l2, polo)
		var tornozelo := joelho + (pe - joelho).limit_length(l2)
		if (pe - joelho).length() < l2:
			tornozelo = pe
		_definir(Osso.COXA_E + i, corpo * _segmento(quad, joelho, polo, _p_artic[i]))
		_definir(Osso.CANELA_E + i, corpo * _segmento(joelho, tornozelo, polo, _p_joelho[i]))
		var bpe := Basis(Vector3.UP, _pelve_yaw) * Basis(Vector3.RIGHT, -_pe_ang[i])
		_definir(Osso.PE_E + i, corpo * Transform3D(bpe, tornozelo - bpe * (_p_tornozelo[i] as Vector3)))
	# Cabeça
	var t_final := corpo * t_tronco
	var pescoco := t_final * _p_pescoco
	var olhar := _olhar_relativo(pose, t_final.basis, pescoco + Vector3.UP * h * 0.09)
	var ac := 1.0 if _primeiro else 1.0 - exp(-RIGIDEZ_CABECA * dt)
	_cab_yaw = lerpf(_cab_yaw, olhar.x, ac)
	_cab_pitch = lerpf(_cab_pitch, olhar.y, ac)
	_cab_vies = lerpf(_cab_vies, _a_cab_vies, ac)
	var bc := t_final.basis * Basis.from_euler(Vector3(_cab_pitch + _cab_vies, _cab_yaw, 0.0))
	_definir(Osso.CABECA, Transform3D(bc, pescoco - bc * _p_pescoco))
	# Mãos
	_atualizar_maos(pose, t_final, dt)
	_atualizar_rosto(pose, olhar, dt)
	_primeiro = false


func _definir(osso: int, t: Transform3D) -> void:
	esqueleto.set_bone_pose_position(osso, t.origin)
	esqueleto.set_bone_pose_rotation(osso, t.basis.get_rotation_quaternion())


## Transformação de um segmento de perna (repouso: vertical, de `pivo` para baixo).
func _segmento(de: Vector3, ate: Vector3, polo: Vector3, pivo: Vector3) -> Transform3D:
	var y := (de - ate).normalized()
	var z := -(polo - y * polo.dot(y)).normalized()
	var x := y.cross(z).normalized()
	z = x.cross(y)
	var b := Basis(x, y, z)
	return Transform3D(b, de - b * pivo)


## IK de dois ossos: devolve a posição do joelho.
func _ik(a: Vector3, alvo: Vector3, l1: float, l2: float, polo: Vector3) -> Vector3:
	var d := alvo - a
	var dist := clampf(d.length(), 0.001, l1 + l2 - 0.0001)
	var dn := d.normalized()
	var cos_a := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var perp := (polo - dn * polo.dot(dn))
	if perp.length() < 0.001:
		perp = Vector3.FORWARD
	perp = perp.normalized()
	return a + dn * (l1 * cos_a) + perp * (l1 * sqrt(1.0 - cos_a * cos_a))


## Yaw/pitch da cabeça (relativos ao tronco) para olhar o ponto pedido, já limitados.
func _olhar_relativo(pose: Pose, base_tronco: Basis, cabeca: Vector3) -> Vector2:
	if pose.olhar_para == Vector3.ZERO or not is_inside_tree():
		return Vector2.ZERO
	var d := to_local(pose.olhar_para) - cabeca
	d = base_tronco.orthonormalized().inverse() * d
	var yaw := atan2(-d.x, -d.z)
	var pitch := atan2(d.y, Vector2(d.x, d.z).length())
	return Vector2(clampf(yaw, -LIMITE_YAW_CABECA, LIMITE_YAW_CABECA),
		clampf(pitch, LIMITE_PITCH_CABECA.x, LIMITE_PITCH_CABECA.y))


func _olhar_yaw_no(pose: Pose) -> float:
	if pose.olhar_para == Vector3.ZERO or not is_inside_tree():
		return 0.0
	var d := to_local(pose.olhar_para)
	return atan2(-d.x, -d.z)


## Estado de pose realmente usado: comemorar/lamentar só substituem poses "livres".
func _estado_efetivo(pose: Pose) -> Pose.Estado:
	if _t_reacao > 0.0 and (pose.estado == Pose.Estado.PRONTO or pose.estado == Pose.Estado.DESLOCAMENTO):
		if _reacao == Reacao.COMEMORAR:
			return Pose.Estado.COMEMORAR
		if _reacao == Reacao.LAMENTAR:
			return Pose.Estado.LAMENTAR
	return pose.estado


func _esta_no_ar() -> bool:
	return is_inside_tree() and global_position.y > ALTURA_NO_AR


## Detecta a aterrissagem e dispara o "amortecimento" (joelhos e tronco absorvem o impacto).
func _atualizar_impacto(dt: float) -> void:
	var ar := _esta_no_ar()
	if _no_ar_antes and not ar:
		_impacto = 1.0
	_no_ar_antes = ar
	_impacto = maxf(0.0, _impacto - dt / IMPACTO_TEMPO)


## Vetor de expressão alvo [abre, sobr_incl, sobr_alt, curva, aberta, larg, feliz] para o estado.
func _expressao_alvo(est: Pose.Estado, p: float) -> Array:
	var r := reacao_atual()
	match r:
		Reacao.COMEMORAR: return [0.9, -0.2, 0.6, 1.0, 0.8, 1.15, 1.0]
		Reacao.BOM_PASSE: return [1.0, -0.1, 0.4, 1.0, 0.2, 1.1, 1.0]
		Reacao.LAMENTAR: return [0.75, -0.9, 0.2, -1.0, 0.0, 0.8, 0.0]
		Reacao.ERRO: return [0.5, 0.5, -0.4, -1.0, 0.45, 1.0, 0.0]
		Reacao.SUSTO: return [1.25, -0.5, 1.0, 0.0, 1.0, 0.55, 0.0]
	match est:
		Pose.Estado.CARREGANDO_SALTO, Pose.Estado.PASSADA:
			return [0.9, 0.5 + 0.4 * p, -0.1, 0.0, 0.0, 0.8, 0.0]
		Pose.Estado.SALTO_ATAQUE:
			return [0.6, 0.9, -0.2, 0.0, 0.3, 0.9, 0.0]
		Pose.Estado.BATIDA:
			return [0.4, 1.0, -0.3, -0.2, 0.9, 1.0, 0.0]  # grito de esforço
		Pose.Estado.SAQUE_LANCAMENTO, Pose.Estado.SAQUE_POR_BAIXO:
			return [1.0, 0.3, 0.0, 0.0, 0.0, 0.8, 0.0]
		Pose.Estado.SAQUE_BATIDA:
			return [0.55, 0.8, -0.2, 0.0, 1.0, 0.5, 0.0]  # 'o' de esforço
		Pose.Estado.SALTO_BLOQUEIO:
			return [1.1, 0.6, 0.1, -0.2, 0.5, 0.85, 0.0]
		Pose.Estado.MANCHETE:
			return [0.95, 0.5, -0.1, -0.1, 0.0, 0.75, 0.0]
		Pose.Estado.TOQUE:
			return [1.1, 0.1, 0.3, 0.1, 0.0, 0.8, 0.0]
		Pose.Estado.PEIXINHO:
			return [1.2, -0.3, 0.7, 0.0, 0.85, 0.9, 0.0]
		Pose.Estado.CAIDO:
			return [0.5, 0.4, -0.2, -0.8, 0.0, 1.0, 0.0]
		Pose.Estado.COMEMORAR:
			return [0.9, -0.2, 0.6, 1.0, 0.8, 1.15, 1.0]
		Pose.Estado.LAMENTAR:
			return [0.75, -0.9, 0.2, -1.0, 0.0, 0.8, 0.0]
		Pose.Estado.CORRENDO:
			return [1.0, 0.3, 0.0, 0.1, 0.0, 0.9, 0.0]
	return [1.0, 0.1, 0.0, 0.35, 0.0, 1.0, 0.0]  # neutro/pronto: levemente simpático


## Rosto: suaviza a expressão, desliza os olhos até a bola, pisca e manda tudo para o shader.
func _atualizar_rosto(pose: Pose, olhar: Vector2, dt: float) -> void:
	if material == null:
		return
	var est := _estado_efetivo(pose)
	var alvo := _expressao_alvo(est, clampf(pose.progresso, 0.0, 1.0))
	var k := 1.0 if _primeiro else 1.0 - exp(-RIGIDEZ_ROSTO * dt)
	for i in _expr.size():
		_expr[i] = lerpf(_expr[i], alvo[i], k)
	# Olhos: sobra do giro da cabeça (que atrasa/limita) vira deslocamento da pupila.
	var dir_alvo := Vector2.ZERO
	if pose.olhar_para != Vector3.ZERO:
		dir_alvo = Vector2(-(olhar.x - _cab_yaw), olhar.y - _cab_pitch) * GANHO_OLHAR
		dir_alvo = dir_alvo.limit_length(1.0)
	_olho_dir = _olho_dir.lerp(dir_alvo, 1.0 - exp(-RIGIDEZ_ROSTO * 1.5 * dt))
	# Piscada aleatória.
	_t_piscar -= dt
	if _t_piscar <= 0.0:
		_piscando = PISCADA_DURACAO
		_t_piscar = _rng.randf_range(PISCADA_INTERVALO.x, PISCADA_INTERVALO.y)
	var fecha := 0.0
	if _piscando > 0.0:
		_piscando = maxf(0.0, _piscando - dt)
		fecha = sin(PI * (1.0 - _piscando / PISCADA_DURACAO))
	material.set_shader_parameter("olho_abre", _expr[EX_ABRE] * (1.0 - fecha))
	material.set_shader_parameter("olhar", _olho_dir)
	material.set_shader_parameter("sobr_incl", _expr[EX_SOBR_INCL])
	material.set_shader_parameter("sobr_alt", _expr[EX_SOBR_ALT])
	material.set_shader_parameter("boca_curva", _expr[EX_CURVA])
	material.set_shader_parameter("boca_aberta", _expr[EX_ABERTA])
	material.set_shader_parameter("boca_larg", _expr[EX_LARG])
	material.set_shader_parameter("olho_feliz", _expr[EX_FELIZ])


## Define os alvos de todos os parâmetros conforme o estado da pose.
func _calcular_alvos(pose: Pose, dt: float) -> void:
	var h := _h
	var s := 1.0 if pose.destro else -1.0
	var p := clampf(pose.progresso, 0.0, 1.0)
	# Velocidade no espaço do corpo
	var vl := Vector3.ZERO
	if is_inside_tree():
		vl = global_transform.basis.orthonormalized().inverse() * pose.velocidade
	var vh := Vector3(vl.x, 0, vl.z)
	var rapidez := vh.length()
	var dir := vh / rapidez if rapidez > 0.05 else Vector3.FORWARD
	var respira := sin(_tempo * 2.2) * h * 0.004
	var est := _estado_efetivo(pose)
	var no_ar := _esta_no_ar()

	# Padrões (em pé, relaxado)
	_rigidez = RIGIDEZ
	_rigidez_maos = RIGIDEZ * 1.4
	_a_incl = 0.08
	_a_torcao = 0.0
	_a_rolagem = 0.0
	_a_pelve = Vector3(0, -h * 0.012 + respira, 0)
	_a_pelve_yaw = 0.0
	_a_corpo_ang = 0.0
	_a_corpo_desl = Vector3.ZERO
	for i in 2:
		var si := -1.0 if i == 0 else 1.0
		_a_pes[i] = Vector3(si * h * 0.08, h * F_TORNOZELO, 0)
		_a_pe_ang[i] = 0.0
		_a_maos_tronco[i] = Vector3(si * h * 0.17, h * 0.5, -h * 0.03)
	var olhar_yaw := clampf(_olhar_yaw_no(pose), -1.0, 1.0)
	_a_cab_vies = 0.0
	# Amortecimento da aterrissagem (vale para qualquer pose no chão).
	if not no_ar and _impacto > 0.0:
		_a_pelve.y -= h * IMPACTO_PELVE * _impacto
	_a_incl += IMPACTO_INCL * _impacto

	match est:
		Pose.Estado.PRONTO:
			_base_pronto(h, 0.05, 0.26)
			# Idle vivo: respira com o tronco, passa o peso de um pé para o outro, ombros mexem.
			_a_incl += sin(_tempo * 2.2) * 0.02
			_a_rolagem = sin(_tempo * 0.9) * 0.035
			_a_pelve.x += sin(_tempo * 0.9) * h * 0.008
			_a_torcao = olhar_yaw * 0.3 + sin(_tempo * 0.6) * 0.04
			for i in 2:
				var si := -1.0 if i == 0 else 1.0
				_a_maos_tronco[i] = Vector3(si * h * 0.13, h * 0.62 + respira, -h * 0.22)
		Pose.Estado.CORRENDO:
			_ciclo_passos(h, dir, rapidez, dt, false)
			_a_incl = 0.12 + 0.035 * clampf(-vh.z, -2.0, 6.0)
			_a_rolagem = clampf(vh.x * 0.03, -0.12, 0.12)
		Pose.Estado.DESLOCAMENTO:
			_base_pronto(h, 0.06, 0.28)
			_ciclo_passos(h, dir, rapidez, dt, true)
			_a_torcao = olhar_yaw * 0.3
			_a_rolagem = clampf(-vh.x * 0.02, -0.08, 0.08)
			for i in 2:
				var si := -1.0 if i == 0 else 1.0
				_a_maos_tronco[i] = Vector3(si * h * 0.14, h * 0.6, -h * 0.2)
		Pose.Estado.PASSADA:
			_ciclo_passos(h, dir, maxf(rapidez, 2.5), dt, false)
			_a_incl = 0.3 + 0.2 * p
			_a_pelve.y -= h * 0.06 * smoothstep(0.5, 1.0, p)
			for i in 2:
				var si := -1.0 if i == 0 else 1.0
				var atras := Vector3(si * h * 0.16, h * 0.6, h * 0.34)
				_a_maos_tronco[i] = (_a_maos_tronco[i] as Vector3).lerp(atras, smoothstep(0.0, 0.8, p))
		Pose.Estado.CARREGANDO_SALTO:
			_base_pronto(h, 0.05 + 0.13 * p, 0.25 + 0.35 * p)
			_a_pes[0].z -= h * 0.04 * s
			_a_pes[1].z += h * 0.04 * s
			for i in 2:
				var si := -1.0 if i == 0 else 1.0
				_a_maos_tronco[i] = Vector3(si * h * 0.15, h * (0.62 - 0.1 * p), h * (0.1 + 0.26 * p))
		Pose.Estado.SALTO_ATAQUE:
			_rigidez_maos = RIGIDEZ_RAPIDA * 0.7
			_no_ar(h, 0.12)
			_a_incl = -0.32
			_a_torcao = -0.65 * s
			_a_pelve.z -= h * 0.04  # quadril projetado à frente = peito arqueado
			_a_rolagem = 0.12 * s
			_a_maos_tronco[_dom(s)] = Vector3(s * h * 0.18, h * 1.0, h * 0.12)
			_a_maos_tronco[_ndom(s)] = Vector3(-s * h * 0.12, h * 1.22, -h * 0.22)
		Pose.Estado.BATIDA, Pose.Estado.SAQUE_BATIDA:
			_rigidez = RIGIDEZ_RAPIDA
			_rigidez_maos = RIGIDEZ_RAPIDA * 1.5
			if pose.estado == Pose.Estado.BATIDA:
				_no_ar(h, 0.12)
			else:
				_base_saque(h, s)
			_a_incl = lerpf(-0.32, 0.45, smoothstep(0.1, 0.8, p))
			_a_torcao = lerpf(-0.65, 0.4, smoothstep(0.05, 0.7, p)) * s
			# Chicote: o tronco arqueia para trás, depois dobra lateralmente sobre a bola.
			_a_pelve.z -= h * 0.04 * (1.0 - smoothstep(0.1, 0.5, p))
			_a_rolagem = lerpf(0.12, -0.2, smoothstep(0.15, 0.6, p)) * s
			if pose.estado == Pose.Estado.BATIDA:
				# Depois do contato as pernas se estendem para a queda.
				for i in 2:
					_a_pes[i].y -= h * 0.06 * smoothstep(0.55, 1.0, p)
					_a_pes[i].z -= h * 0.05 * smoothstep(0.4, 0.9, p)
				_a_cab_vies = 0.25 * smoothstep(0.3, 0.7, p)  # olha a bola descendo
			var armada := Vector3(s * h * 0.18, h * 1.0, h * 0.12)
			var contato := Vector3(s * h * 0.09, h * 1.4, -h * 0.16)
			var fim := Vector3(-s * h * 0.06, h * 0.52, -h * 0.24)
			_a_maos_tronco[_dom(s)] = _curva(armada, contato, fim, p, 0.35)
			_a_maos_tronco[_ndom(s)] = Vector3(-s * h * 0.12, h * 1.22, -h * 0.22).lerp(
				Vector3(-s * h * 0.08, h * 0.66, -h * 0.12), smoothstep(0.0, 0.5, p))
		Pose.Estado.SALTO_BLOQUEIO:
			_no_ar(h, 0.06)
			_a_incl = 0.05
			_a_cab_vies = -0.2
			for i in 2:
				var si := -1.0 if i == 0 else 1.0
				# Braços retos e punho jogado para a frente, por cima da rede.
				_a_maos_tronco[i] = Vector3(si * h * 0.08, h * 1.46, -h * (0.06 + 0.12 * smoothstep(0.0, 0.5, p)))
		Pose.Estado.MANCHETE:
			# Antecipação: agacha e arma; no contato as pernas empurram (sobe); depois absorve.
			var empurra := smoothstep(0.1, 0.5, p)
			_base_pronto(h, 0.17 - 0.07 * empurra + 0.03 * smoothstep(0.6, 1.0, p), 0.5 - 0.12 * empurra)
			_a_cab_vies = 0.12
			for i in 2:
				var si := -1.0 if i == 0 else 1.0
				_a_pes[i].x = si * h * 0.15
				_a_maos_tronco[i] = Vector3(si * h * 0.034, h * (0.56 + 0.07 * empurra), -h * (0.36 + 0.05 * empurra))
		Pose.Estado.TOQUE:
			var alto := smoothstep(0.1, 0.5, p)
			if no_ar:
				_no_ar(h, 0.1)
			else:
				_base_pronto(h, 0.09 * (1.0 - alto), -0.04)  # agacha e estende as pernas junto com os braços
			# De costas (bola atrás do corpo): arqueia o tronco e projeta o quadril.
			var atras := 0.0
			if pose.usar_alvo_maos and is_inside_tree():
				atras = clampf(to_local(pose.alvo_maos).z / (h * 0.15), 0.0, 1.0)
			_a_incl = -0.04 - 0.38 * atras
			_a_pelve.z -= h * 0.05 * atras
			_a_cab_vies = -0.25 - 0.2 * atras
			for i in 2:
				var si := -1.0 if i == 0 else 1.0
				_a_maos_tronco[i] = Vector3(si * h * 0.05, h * (0.95 + 0.1 * alto), -h * (0.2 - 0.16 * atras))
		Pose.Estado.SAQUE_LANCAMENTO:
			_base_saque(h, s)
			_a_torcao = -0.4 * s
			_a_incl = 0.1 - 0.3 * smoothstep(0.2, 1.0, p)  # inclina para trás acompanhando a bola
			_a_cab_vies = -0.45 * smoothstep(0.1, 0.8, p)  # olha a bola subindo
			_a_maos_tronco[_ndom(s)] = Vector3(-s * h * 0.05, h * 0.62, -h * 0.24).lerp(
				Vector3(-s * h * 0.05, h * 1.25, -h * 0.2), smoothstep(0.0, 1.0, p))
			_a_maos_tronco[_dom(s)] = Vector3(s * h * 0.14, h * 0.62, h * 0.0).lerp(
				Vector3(s * h * 0.18, h * 1.0, h * 0.12), smoothstep(0.2, 1.0, p))
		Pose.Estado.SAQUE_POR_BAIXO:
			_rigidez_maos = RIGIDEZ_RAPIDA
			_base_saque(h, s)
			_a_incl = 0.42
			_a_pelve.y -= h * 0.05
			var ang := lerpf(1.1, -1.4, p)
			var ombro: Vector3 = _p_ombro[_dom(s)]
			_a_maos_tronco[_dom(s)] = ombro + Vector3(0, -cos(ang), sin(ang)) * _braco * 0.92
			_a_maos_tronco[_ndom(s)] = Vector3(-s * h * 0.04, h * 0.56, -h * 0.34).lerp(
				Vector3(-s * h * 0.16, h * 0.5, -h * 0.1), smoothstep(0.4, 0.7, p))
		Pose.Estado.PEIXINHO:
			_rigidez = RIGIDEZ * 1.6
			_rigidez_maos = RIGIDEZ_RAPIDA
			var voo := smoothstep(0.0, 0.55, p)
			_a_corpo_ang = lerpf(0.35, 1.42, voo)
			_a_corpo_desl = Vector3(0, -(h * F_QUADRIL - h * 0.1) * smoothstep(0.15, 1.0, p),
				-h * 0.2 * voo)
			_a_incl = -0.15
			_a_cab_vies = -0.5
			for i in 2:
				var si := -1.0 if i == 0 else 1.0
				_a_pes[i] = Vector3(si * h * 0.07, h * (F_TORNOZELO + 0.02), h * 0.04)
				_a_pe_ang[i] = -1.1
				_a_maos_tronco[i] = Vector3(si * h * 0.11, h * 1.25, -h * 0.1)
		Pose.Estado.CAIDO:
			var lev := smoothstep(0.25, 1.0, p)
			_a_corpo_ang = lerpf(1.42, 0.0, lev)
			_a_corpo_desl = Vector3(0, -(h * F_QUADRIL - h * 0.1) * (1.0 - lev), -h * 0.2 * (1.0 - lev))
			for i in 2:
				var si := -1.0 if i == 0 else 1.0
				_a_pes[i] = Vector3(si * h * 0.08, h * F_TORNOZELO, h * 0.05 * (1.0 - lev))
				_a_pe_ang[i] = -1.1 * (1.0 - lev)
				_a_maos_tronco[i] = Vector3(si * h * 0.15, h * 0.72, -h * 0.25)
		Pose.Estado.COMEMORAR:
			# Pulinhos com braços para cima alternando, peito aberto.
			var fase := _tempo * 7.0
			var pulo := absf(sin(fase))
			_rigidez = RIGIDEZ_RAPIDA
			_rigidez_maos = RIGIDEZ_RAPIDA
			_a_pelve.y += h * 0.03 * pulo
			_a_incl = -0.14
			_a_cab_vies = -0.2
			_a_rolagem = sin(fase * 0.5) * 0.08
			for i in 2:
				var si := -1.0 if i == 0 else 1.0
				_a_pes[i].y += h * 0.07 * pulo
				var bate := sin(fase * 0.5 + (0.0 if i == 0 else PI)) * 0.04
				_a_maos_tronco[i] = Vector3(si * h * (0.24 + bate), h * (1.2 + 0.05 * pulo), -h * 0.05)
		Pose.Estado.LAMENTAR:
			# Cabeça baixa, ombros caídos, mãos na cintura/pendendo; balanço lento.
			_a_incl = 0.3
			_a_cab_vies = 0.55
			_a_pelve.y -= h * 0.02
			_a_rolagem = sin(_tempo * 1.2) * 0.04
			_a_torcao = sin(_tempo * 0.8) * 0.1
			for i in 2:
				var si := -1.0 if i == 0 else 1.0
				_a_maos_tronco[i] = Vector3(si * h * 0.18, h * 0.5, -h * 0.02)


func _dom(s: float) -> int:
	return 1 if s > 0.0 else 0


func _ndom(s: float) -> int:
	return 0 if s > 0.0 else 1


## Base de expectativa: pelve abaixada, tronco inclinado, pés afastados (um levemente à frente).
func _base_pronto(h: float, abaixa: float, incl: float) -> void:
	_a_pelve.y -= h * abaixa
	_a_incl = incl
	for i in 2:
		var si := -1.0 if i == 0 else 1.0
		_a_pes[i] = Vector3(si * h * 0.13, h * F_TORNOZELO, -si * h * 0.025)


## Base do saque: pé não dominante à frente, pelve girada.
func _base_saque(h: float, s: float) -> void:
	_a_pelve_yaw = -0.3 * s
	_a_pes[_ndom(s)] = Vector3(-s * h * 0.08, h * F_TORNOZELO, -h * 0.12)
	_a_pes[_dom(s)] = Vector3(s * h * 0.1, h * F_TORNOZELO, h * 0.1)


## No ar: pernas um pouco dobradas para trás, pontas dos pés para baixo.
func _no_ar(h: float, encolhe: float) -> void:
	_a_pelve = Vector3.ZERO  # pelve na altura de pé: alcance no salto = alcance em pé + impulsão
	for i in 2:
		var si := -1.0 if i == 0 else 1.0
		_a_pes[i] = Vector3(si * h * 0.075, h * (F_TORNOZELO + encolhe), h * encolhe * 0.9)
		_a_pe_ang[i] = -0.7
	_a_pes[0].y += h * 0.04
	_a_pes[0].z += h * 0.03


## Ciclo de passos (corrida ou deslocamento curto) guiado pela velocidade.
func _ciclo_passos(h: float, dir: Vector3, rapidez: float, dt: float, curto: bool) -> void:
	var esc := h / 1.8
	var amp := clampf(0.1 + 0.07 * rapidez, 0.1, 0.45) * esc
	var ergue := h * 0.1
	if curto:
		amp = clampf(0.07 + 0.04 * rapidez, 0.07, 0.2) * esc
		ergue = h * 0.035
	var w := minf(TAU * rapidez / (4.0 * amp), TAU * 2.8)
	_fase = wrapf(_fase + w * dt, 0.0, TAU)
	var mistura := smoothstep(0.15, 0.8, rapidez)
	var frente := dir.z < -0.3 and not curto
	for i in 2:
		var si := -1.0 if i == 0 else 1.0
		var f := _fase + (0.0 if i == 0 else PI)
		var base: Vector3 = _a_pes[i]
		if not curto:
			base = Vector3(si * h * 0.07, h * F_TORNOZELO, 0)
		_a_pes[i] = base + (dir * amp * cos(f) + Vector3.UP * ergue * maxf(0.0, -sin(f))) * mistura
		_a_pe_ang[i] = 0.35 * maxf(0.0, -sin(f)) * mistura * (0.0 if curto else 1.0)
		if frente:
			# Braços balançam ao contrário das pernas.
			var balanco := cos(f) * mistura
			_a_maos_tronco[i] = Vector3(si * h * 0.16, h * (0.55 + 0.06 * maxf(0.0, -balanco)),
				h * (0.02 + 0.2 * balanco))
	_a_pelve.y -= h * 0.018 * absf(sin(_fase)) * mistura


## Curva de 3 pontos: vai de `a` até `b` (em t = meio) e segue até `c`, passando em arco.
func _curva(a: Vector3, b: Vector3, c: Vector3, t: float, meio: float) -> Vector3:
	if t < meio:
		var u := smoothstep(0.0, 1.0, t / meio)
		var ctrl := (a + b) * 0.5 + Vector3.UP * _h * 0.12
		return a.lerp(ctrl, u).lerp(ctrl.lerp(b, u), u)
	var v := (t - meio) / (1.0 - meio)
	var ctrl2 := (b + c) * 0.5 + Vector3.FORWARD * _h * 0.15
	return b.lerp(ctrl2, v).lerp(ctrl2.lerp(c, v), v)


func _atualizar_maos(pose: Pose, t_tronco: Transform3D, dt: float) -> void:
	var s := 1.0 if pose.destro else -1.0
	var p := clampf(pose.progresso, 0.0, 1.0)
	var alvo := [t_tronco * (_a_maos_tronco[0] as Vector3), t_tronco * (_a_maos_tronco[1] as Vector3)]
	if pose.usar_alvo_maos and is_inside_tree():
		var ponto := to_local(pose.alvo_maos)
		var lado := t_tronco.basis.x.normalized()
		match pose.estado:
			Pose.Estado.MANCHETE, Pose.Estado.TOQUE, Pose.Estado.SALTO_BLOQUEIO, Pose.Estado.PEIXINHO:
				var meia := _h * (0.09 if pose.estado == Pose.Estado.SALTO_BLOQUEIO else 0.04)
				if pose.estado == Pose.Estado.TOQUE:
					meia = _h * 0.05
				# Contato pela frente da plataforma/mãos: o centro da mão fica atrás do ponto da bola.
				alvo[0] = ponto - lado * meia
				alvo[1] = ponto + lado * meia
			Pose.Estado.BATIDA, Pose.Estado.SAQUE_BATIDA, Pose.Estado.SAQUE_POR_BAIXO:
				var centro := 0.35 if pose.estado != Pose.Estado.SAQUE_POR_BAIXO else 0.5
				var w := 1.0 - smoothstep(0.0, 0.3, absf(p - centro))
				var d := _dom(s)
				alvo[d] = (alvo[d] as Vector3).lerp(ponto, w)
			_:
				pass
	var k := 1.0 if _primeiro else 1.0 - exp(-_rigidez_maos * dt)
	for i in 2:
		var ombro := t_tronco * (_p_ombro[i] as Vector3)
		var a: Vector3 = alvo[i]
		a = ombro + (a - ombro).limit_length(_braco)
		a.y = maxf(a.y, _raio_mao * 0.8)
		_maos[i] = (_maos[i] as Vector3).lerp(a, k)
		_definir(Osso.MAO_E + i, Transform3D(Basis.IDENTITY, _maos[i] - (_p_mao[i] as Vector3)))


# =====================================================================
# Construtor de malha (superfícies em grade, normais suaves, 1 osso por vértice)
# =====================================================================

class Construtor:
	var st := SurfaceTool.new()
	var triangulos := 0

	func _init() -> void:
		st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func finalizar() -> ArrayMesh:
		return st.commit()

	## Superfície de revolução: perfil = [Vector3(y, raio_x, raio_z)] de cima para baixo.
	## `cor` = Color ou Callable(theta, ponto) -> Color. theta = 0 na frente (-Z).
	func torno(perfil: Array, nu: int, xf: Transform3D, cor: Variant, osso: int, regiao := 0,
			tela := Transform3D.IDENTITY) -> void:
		var linhas: Array[PackedVector3Array] = []
		var cores: Array[PackedColorArray] = []
		for pr: Vector3 in perfil:
			var l := PackedVector3Array()
			var c := PackedColorArray()
			for j in nu + 1:
				var t := TAU * float(j % nu) / nu
				var pt := xf * Vector3(pr.y * sin(t), pr.x, -pr.z * cos(t))
				l.append(pt)
				c.append(_cor(cor, t, pt))
			linhas.append(l)
			cores.append(c)
		grade(linhas, cores, osso, regiao, tela)

	## Elipsoide (opcionalmente deformado por k_fn(theta, phi) -> fator do raio).
	## `cor` = Color ou Callable(direcao_unitaria, ponto) -> Color. `base_min` achata embaixo.
	func elipsoide(c: Vector3, r: Vector3, nu: int, nv: int, cor: Variant, osso: int, regiao := 0,
			tela := Transform3D.IDENTITY, k_fn := Callable(), base_min := -INF, b := Basis.IDENTITY) -> void:
		var linhas: Array[PackedVector3Array] = []
		var cores: Array[PackedColorArray] = []
		for i in nv + 1:
			var f := PI * float(i) / nv
			var l := PackedVector3Array()
			var cs := PackedColorArray()
			for j in nu + 1:
				var t := TAU * float(j % nu) / nu
				var d := Vector3(sin(f) * sin(t), cos(f), -sin(f) * cos(t))
				var k := 1.0
				if k_fn.is_valid():
					k = k_fn.call(t, f)
				var pt := c + b * (d * r * k)
				pt.y = maxf(pt.y, base_min)
				l.append(pt)
				if cor is Callable:
					cs.append((cor as Callable).call(d, pt).srgb_to_linear())
				else:
					cs.append((cor as Color).srgb_to_linear())
			linhas.append(l)
			cores.append(cs)
		grade(linhas, cores, osso, regiao, tela)

	func _cor(cor: Variant, t: float, pt: Vector3) -> Color:
		if cor is Callable:
			return (cor as Callable).call(t, pt).srgb_to_linear()
		return (cor as Color).srgb_to_linear()

	static func _chave(p: Vector3) -> Vector3i:
		return Vector3i(roundi(p.x * 20000.0), roundi(p.y * 20000.0), roundi(p.z * 20000.0))

	## Grade de linhas (de cima para baixo) × colunas (theta crescente). Normais = média das faces
	## que tocam cada posição (junta costura e polos).
	func grade(linhas: Array[PackedVector3Array], cores: Array[PackedColorArray], osso: int,
			regiao := 0, tela := Transform3D.IDENTITY) -> void:
		var nv := linhas.size()
		var nu := linhas[0].size()
		var soma := {}
		var tris := []
		for i in nv - 1:
			for j in nu - 1:
				var a := Vector2i(i, j)
				var b := Vector2i(i, j + 1)
				var c := Vector2i(i + 1, j)
				var d := Vector2i(i + 1, j + 1)
				for tri: Array in [[a, b, c], [b, d, c]]:
					var p0: Vector3 = linhas[tri[0].x][tri[0].y]
					var p1: Vector3 = linhas[tri[1].x][tri[1].y]
					var p2: Vector3 = linhas[tri[2].x][tri[2].y]
					var n := (p1 - p0).cross(p2 - p0)
					if n.length_squared() < 1e-14:
						continue
					tris.append(tri)
					for v: Vector2i in tri:
						var kk := _chave(linhas[v.x][v.y])
						soma[kk] = soma.get(kk, Vector3.ZERO) + n
		var ossos := PackedInt32Array([osso, 0, 0, 0])
		var pesos := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
		for tri: Array in tris:
			# Godot: frente = sentido horário visto de fora -> emite a, c, b.
			for idx in [0, 2, 1]:
				var v: Vector2i = tri[idx]
				var pt: Vector3 = linhas[v.x][v.y]
				var n: Vector3 = soma.get(_chave(pt), Vector3.UP)
				var tl := tela * pt
				st.set_color(cores[v.x][v.y])
				st.set_normal(n.normalized())
				st.set_uv(Vector2(tl.x, tl.y))
				st.set_uv2(Vector2(regiao, tl.z))
				st.set_bones(ossos)
				st.set_weights(pesos)
				st.add_vertex(pt)
		triangulos += tris.size()
