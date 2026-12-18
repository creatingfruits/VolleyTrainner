## Monta o cenário inteiro por código no _ready(): quadra de concreto com linhas, rede, alambrado,
## postes de luz, máquinas de bebida, banco, mochilas, prédios, rio, céu, sol e névoa ("hora azul").
## Objetos parecidos são juntados em poucas malhas (cada malha = 1 draw call) para rodar leve no celular e na Web.
## Uso: adicionar um nó ConstrutorCenario na cena (ou instanciar por código). Todos os números vêm de
## ConfigQuadra (medidas oficiais) e ConfigCenario (visual). Tudo fica na camada de render 1.
class_name ConstrutorCenario
extends Node3D

const CAMADA_CENARIO := 1
## Proporções pequenas dos objetos (detalhe de forma, não de jogo).
const LADOS_CILINDRO := 6
const ESPESSURA_TRILHO := 0.05
const LARGURA_CABO_REDE := 0.012
const AFASTAMENTO_PAINEL := 0.01

@export var quadra: ConfigQuadra
@export var cenario: ConfigCenario
## Efeitos baratos (torcida, halos, estrelas, sombras, poeira, balanço da rede).
@export var efeitos: ConfigEfeitos

## Luzes e materiais emissivos guardados para acender/apagar (definir_luzes).
var luzes_postes: Array[Light3D] = []
var luzes_maquinas: Array[Light3D] = []
var sol: DirectionalLight3D
## Material da faixa da rede (o EfeitosAmbiente anima o balanço por ele).
var material_rede: ShaderMaterial
var ambiente: WorldEnvironment
var _mat_lampadas: StandardMaterial3D
var _mat_paineis: StandardMaterial3D

# Malhas compartilhadas (uma por material).
var _props := MalhaCenario.new()        # objetos iluminados com cor por vértice
var _lampadas := MalhaCenario.new()     # cabeças das lâmpadas (brilho forte)
var _paineis := MalhaCenario.new()      # frentes das máquinas (brilho médio)
var _predios := MalhaCenario.new()
var _rng := RandomNumberGenerator.new()
var _pontas_luz: Array[Vector3] = []   # posição das lâmpadas (para os halos)
var _torcida := MalhaCenario.new()      # silhuetas da torcida (balançam no shader)
var _halos := MalhaCenario.new()        # halos das lâmpadas
var _feixes := MalhaCenario.new()       # cones de luz embaixo das lâmpadas
## Raio do feixe na saída da lâmpada (m).
const RAIO_FEIXE_LAMPADA := 0.22

# Medidas derivadas.
var _zona := Vector2.ZERO        # meia largura / meio comprimento da zona livre
var _alambrado := Vector2.ZERO   # meia largura / meio comprimento do alambrado
var _z_rio := 0.0                # z da margem do rio (lado do adversário)


func _ready() -> void:
	if quadra == null:
		quadra = load("res://data/quadra_oficial.tres")
	if cenario == null:
		cenario = load("res://data/config_cenario.tres")
	if efeitos == null:
		efeitos = load("res://data/config_efeitos.tres")
	_rng.seed = cenario.semente
	_zona = Vector2(quadra.meia_largura() + quadra.zona_livre_lateral,
		quadra.meio_comprimento() + quadra.zona_livre_fundo)
	_alambrado = _zona + Vector2.ONE * cenario.folga_alambrado
	_z_rio = -(_alambrado.y + cenario.folga_rio)

	_criar_ambiente()
	_criar_sol()
	_criar_chao()
	_criar_rede()
	_criar_alambrado()
	_criar_postes_luz()
	_criar_maquinas()
	_criar_banco_e_mochilas()
	_criar_rio()
	_criar_predios()
	_criar_torcida()
	_finalizar_malhas()
	var fx := EfeitosAmbiente.new()
	fx.name = "EfeitosAmbiente"
	fx.configurar(quadra, efeitos, material_rede)
	add_child(fx)


## Acende/apaga postes e máquinas (0 = apagado, 1 = normal). Útil para "postes acendendo".
func definir_luzes(intensidade: float) -> void:
	for l in luzes_postes:
		l.light_energy = cenario.energia_luz_poste * intensidade
	for l in luzes_maquinas:
		l.light_energy = cenario.energia_luz_maquina * intensidade
	var base := cenario.cor_lampada
	_mat_lampadas.albedo_color = Color(base.r, base.g, base.b) * lerpf(0.25, cenario.energia_emissao_lampada, intensidade)


# ---------------------------------------------------------------- céu, sol, névoa

func _criar_ambiente() -> void:
	var c := cenario
	var mat_ceu := ShaderMaterial.new()
	mat_ceu.shader = load("res://shaders/cenario_ceu.gdshader")
	mat_ceu.set_shader_parameter("cor_zenite", c.cor_ceu_zenite)
	mat_ceu.set_shader_parameter("cor_meio", c.cor_ceu_meio)
	mat_ceu.set_shader_parameter("cor_horizonte", c.cor_ceu_horizonte)
	mat_ceu.set_shader_parameter("cor_abaixo", c.cor_abaixo_horizonte)
	mat_ceu.set_shader_parameter("altura_faixa_quente", c.altura_faixa_quente)
	mat_ceu.set_shader_parameter("altura_meio", c.altura_meio)
	mat_ceu.set_shader_parameter("cor_nuvem", c.cor_nuvem)
	mat_ceu.set_shader_parameter("cor_nuvem_sombra", c.cor_nuvem_sombra)
	mat_ceu.set_shader_parameter("cobertura", c.cobertura_nuvens)
	mat_ceu.set_shader_parameter("opacidade_nuvens", c.opacidade_nuvens)
	mat_ceu.set_shader_parameter("escala_nuvens", c.escala_nuvens)
	mat_ceu.set_shader_parameter("forca_brilho_sol", c.forca_brilho_sol)
	mat_ceu.set_shader_parameter("densidade_estrelas", efeitos.densidade_estrelas)
	mat_ceu.set_shader_parameter("escala_estrelas", efeitos.escala_estrelas)
	mat_ceu.set_shader_parameter("brilho_estrelas", efeitos.brilho_estrelas)
	mat_ceu.set_shader_parameter("cor_estrela", efeitos.cor_estrela)
	var ceu := Sky.new()
	ceu.sky_material = mat_ceu
	ceu.radiance_size = Sky.RADIANCE_SIZE_64

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = ceu
	env.ambient_light_source = Environment.AMBIENT_SOURCE_BG
	env.ambient_light_color = c.cor_ambiente
	env.ambient_light_energy = c.energia_ambiente
	env.ambient_light_sky_contribution = c.contribuicao_ceu_ambiente
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.tonemap_mode = c.tonemap as Environment.ToneMapper
	env.tonemap_exposure = c.exposicao
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = c.cor_nevoa
	env.fog_depth_begin = c.nevoa_inicio
	env.fog_depth_end = c.nevoa_fim
	env.fog_depth_curve = c.nevoa_curva
	env.fog_sky_affect = c.nevoa_afeta_ceu
	env.adjustment_enabled = true
	env.adjustment_brightness = c.ajuste_brilho
	env.adjustment_contrast = c.ajuste_contraste
	env.adjustment_saturation = c.ajuste_saturacao
	ambiente = WorldEnvironment.new()
	ambiente.name = "Ambiente"
	ambiente.environment = env
	add_child(ambiente)


func _criar_sol() -> void:
	var c := cenario
	var el := deg_to_rad(c.elevacao_sol)
	var az := deg_to_rad(c.azimute_sol)
	# Direção de onde a luz vem (lado do adversário, puxado para -X), baixa no horizonte.
	var de_onde := Vector3(-sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	sol = DirectionalLight3D.new()
	sol.name = "Sol"
	sol.basis = Basis.looking_at(-de_onde)
	sol.light_color = c.cor_sol
	sol.light_energy = c.energia_sol
	sol.shadow_enabled = true
	sol.shadow_blur = c.desfoque_sombra
	sol.shadow_normal_bias = 1.5
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sol.directional_shadow_max_distance = c.distancia_max_sombra
	sol.directional_shadow_blend_splits = true
	add_child(sol)


# ---------------------------------------------------------------- chão

func _criar_chao() -> void:
	var c := cenario
	var m := MalhaCenario.new()
	var x0 := -(_alambrado.x + c.margem_chao)
	var x1 := -x0
	var z1 := _alambrado.y + c.margem_chao
	m.quad(Vector3(x0, 0, _z_rio), Vector3(x1, 0, _z_rio), Vector3(x1, 0, z1), Vector3(x0, 0, z1),
		Vector3.UP, Color.WHITE)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/cenario_chao.gdshader")
	mat.set_shader_parameter("cor_concreto", c.cor_concreto)
	mat.set_shader_parameter("cor_concreto_fora", c.cor_concreto_fora)
	mat.set_shader_parameter("cor_quadra", c.cor_quadra)
	mat.set_shader_parameter("cor_linha", c.cor_linha)
	mat.set_shader_parameter("cor_rua", c.cor_rua)
	mat.set_shader_parameter("meia_alambrado", _alambrado)
	mat.set_shader_parameter("variacao", c.variacao_concreto)
	mat.set_shader_parameter("meia_quadra", Vector2(quadra.meia_largura(), quadra.meio_comprimento()))
	mat.set_shader_parameter("meia_zona", _zona)
	mat.set_shader_parameter("espessura_linha", quadra.espessura_linha)
	mat.set_shader_parameter("linha_ataque", quadra.linha_ataque)
	mat.set_shader_parameter("espaco_juntas", c.espaco_juntas)
	mat.set_shader_parameter("linha_min_pixels", c.linha_min_pixels)
	var chao := _instancia("Chao", m.gerar(), mat)
	chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- rede

func _criar_rede() -> void:
	var q := quadra
	var c := cenario
	var topo := q.altura_rede
	var base := q.altura_rede - q.faixa_rede
	var meia_rede := q.comprimento_rede * 0.5
	var x_poste := q.meia_largura() + q.distancia_postes

	# Postes e cabos (presos do fim da rede até o poste, em cima e embaixo).
	for lado in [-1.0, 1.0]:
		var s: float = lado
		_props.cilindro(Transform3D(Basis(), Vector3(s * x_poste, 0, 0)), q.diametro_poste * 0.5,
			topo + c.sobra_poste_rede, c.cor_poste, LADOS_CILINDRO + 2)
		var comp_cabo := x_poste - meia_rede
		var meio_cabo := (x_poste + meia_rede) * 0.5 * s
		for y: float in [topo - c.largura_fita_superior * 0.5, base + c.largura_fita_inferior * 0.5]:
			_props.caixa(Transform3D(Basis(), Vector3(meio_cabo, y, 0)),
				Vector3(comp_cabo, LARGURA_CABO_REDE, LARGURA_CABO_REDE), c.cor_fita)

		# Antena listrada vermelho/branco: da borda de baixo da rede até altura_antena_acima acima do topo.
		var raio := c.diametro_antena_visual * 0.5
		var x_ant := s * (q.meia_largura() + c.largura_faixa_lateral * 0.5 + raio)
		var y := base
		var i := 0
		var y_fim := topo + q.altura_antena_acima
		while y < y_fim - 0.001:
			var seg := minf(c.segmento_antena, y_fim - y)
			var cor := c.cor_antena_a if i % 2 == 0 else c.cor_antena_b
			_props.cilindro(Transform3D(Basis(), Vector3(x_ant, y, 0)), raio, seg, cor, LADOS_CILINDRO,
				y + seg >= y_fim - 0.001)
			y += seg
			i += 1

	# Faixa da rede: grade de quads vazados (desenhados pelo shader), subdividida para poder balançar.
	# UV em metros.
	var m := MalhaCenario.new()
	var div := efeitos.rede_divisoes
	for ix in div.x:
		for iy in div.y:
			var u0 := float(ix) / div.x
			var u1 := float(ix + 1) / div.x
			var v0 := float(iy) / div.y
			var v1 := float(iy + 1) / div.y
			var x0 := lerpf(-meia_rede, meia_rede, u0)
			var x1 := lerpf(-meia_rede, meia_rede, u1)
			var y0 := lerpf(base, topo, v0)
			var y1 := lerpf(base, topo, v1)
			var uvs := PackedVector2Array([Vector2(u0 * q.comprimento_rede, v0 * q.faixa_rede),
				Vector2(u1 * q.comprimento_rede, v0 * q.faixa_rede),
				Vector2(u1 * q.comprimento_rede, v1 * q.faixa_rede),
				Vector2(u0 * q.comprimento_rede, v1 * q.faixa_rede)])
			m.quad(Vector3(x0, y0, 0), Vector3(x1, y0, 0), Vector3(x1, y1, 0), Vector3(x0, y1, 0),
				Vector3.BACK, Color.WHITE, uvs)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/cenario_rede.gdshader")
	mat.set_shader_parameter("cor_malha", c.cor_malha)
	mat.set_shader_parameter("cor_fita", c.cor_fita)
	mat.set_shader_parameter("comprimento", q.comprimento_rede)
	mat.set_shader_parameter("altura_faixa", q.faixa_rede)
	mat.set_shader_parameter("meia_largura_quadra", q.meia_largura())
	mat.set_shader_parameter("fita_superior", c.largura_fita_superior)
	mat.set_shader_parameter("fita_inferior", c.largura_fita_inferior)
	mat.set_shader_parameter("largura_faixa_lateral", c.largura_faixa_lateral)
	mat.set_shader_parameter("tamanho_quadrado", c.tamanho_quadrado_malha)
	mat.set_shader_parameter("espessura_fio", c.espessura_fio_malha)
	mat.set_shader_parameter("opacidade_longe", c.opacidade_malha_longe)
	material_rede = mat
	var rede := _instancia("Rede", m.gerar(), mat)
	rede.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- alambrado

func _criar_alambrado() -> void:
	var c := cenario
	var ax := _alambrado.x
	var az := _alambrado.y
	var h := c.altura_alambrado
	var cantos := [Vector3(-ax, 0, -az), Vector3(ax, 0, -az), Vector3(ax, 0, az), Vector3(-ax, 0, az)]
	var m := MalhaCenario.new()
	var r := c.diametro_poste_alambrado * 0.5
	for i in 4:
		var a: Vector3 = cantos[i]
		var b: Vector3 = cantos[(i + 1) % 4]
		var comp := a.distance_to(b)
		var dir := (b - a) / comp
		var normal := dir.cross(Vector3.UP)
		var uvs := PackedVector2Array([Vector2(0, 0), Vector2(comp, 0), Vector2(comp, h), Vector2(0, h)])
		m.quad(a, b, b + Vector3.UP * h, a + Vector3.UP * h, normal, Color.WHITE, uvs)
		# Postes ao longo do lado e trilho em cima e embaixo.
		var n_postes := ceili(comp / c.espaco_postes_alambrado)
		for k in n_postes:
			var p := a + dir * (comp * k / n_postes)
			_props.cilindro(Transform3D(Basis(), p), r, h, c.cor_poste_alambrado, LADOS_CILINDRO)
		var meio := (a + b) * 0.5
		var tam := Vector3(comp, ESPESSURA_TRILHO, ESPESSURA_TRILHO) if absf(dir.x) > 0.5 \
			else Vector3(ESPESSURA_TRILHO, ESPESSURA_TRILHO, comp)
		_props.caixa(Transform3D(Basis(), meio + Vector3.UP * h), tam, c.cor_poste_alambrado)
		_props.caixa(Transform3D(Basis(), meio + Vector3.UP * ESPESSURA_TRILHO), tam, c.cor_poste_alambrado)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/cenario_alambrado.gdshader")
	mat.set_shader_parameter("cor_arame", c.cor_alambrado)
	mat.set_shader_parameter("tamanho_losango", c.tamanho_losango)
	mat.set_shader_parameter("espessura_arame", c.espessura_arame)
	mat.set_shader_parameter("opacidade_longe", c.opacidade_alambrado_longe)
	var alambrado := _instancia("Alambrado", m.gerar(), mat)
	alambrado.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- postes de luz

func _criar_postes_luz() -> void:
	var c := cenario
	var n := maxi(c.quantidade_postes, 0)
	if n == 0:
		return
	var por_lado := ceili(n / 2.0)
	var x := _alambrado.x + c.comprimento_braco * 0.5
	var posicoes: Array[Vector3] = []
	for i in n:
		var lado := -1.0 if i % 2 == 0 else 1.0
		var k := i / 2
		var t := 0.5 if por_lado == 1 else float(k) / (por_lado - 1)
		posicoes.append(Vector3(lado * x, 0, lerpf(-_zona.y, _zona.y, t) * 0.85))
	# Luz dinâmica de verdade só nos postes mais afastados do meio (cobrem a quadra toda).
	var ordem := range(n)
	ordem.sort_custom(func(a: int, b: int) -> bool: return absf(posicoes[a].z) > absf(posicoes[b].z))
	var lampada_tam := Vector3(0.5, 0.12, 0.25)
	for i in n:
		var p := posicoes[i]
		var para_dentro := -signf(p.x)
		_props.cilindro(Transform3D(Basis(), p), c.diametro_poste_luz * 0.5, c.altura_poste_luz,
			c.cor_ferro, LADOS_CILINDRO)
		var topo := p + Vector3.UP * c.altura_poste_luz
		var ponta := topo + Vector3(para_dentro * c.comprimento_braco, 0, 0)
		_props.caixa(Transform3D(Basis(), (topo + ponta) * 0.5),
			Vector3(c.comprimento_braco, 0.08, 0.08), c.cor_ferro)
		# Tampa escura em cima e a luminária inteira brilhando embaixo (lê como "acesa" de qualquer ângulo).
		_props.caixa(Transform3D(Basis(), ponta + Vector3.UP * lampada_tam.y * 0.75),
			Vector3(lampada_tam.x, lampada_tam.y * 0.5, lampada_tam.z) * 1.05, c.cor_ferro)
		_lampadas.caixa(Transform3D(Basis(), ponta), lampada_tam, Color.WHITE, false)
		_pontas_luz.append(ponta - Vector3.UP * lampada_tam.y * 0.5)
		var y := ponta.y - lampada_tam.y * 0.5
		if ordem.find(i) < c.luzes_dinamicas_postes:
			var luz := SpotLight3D.new()
			luz.name = "LuzPoste%d" % i
			luz.position = Vector3(ponta.x, y - 0.05, ponta.z)
			# Aponta para baixo e um pouco para o centro da quadra.
			var alvo := Vector3(p.x * 0.35, 0, p.z * 0.6)
			luz.basis = Basis.looking_at(alvo - luz.position)
			luz.light_color = c.cor_lampada
			luz.light_energy = c.energia_luz_poste
			luz.spot_range = c.alcance_luz_poste
			luz.spot_angle = c.angulo_luz_poste
			luz.spot_attenuation = 0.8
			luz.shadow_enabled = false
			add_child(luz)
			luzes_postes.append(luz)


# ---------------------------------------------------------------- máquinas de bebida

func _criar_maquinas() -> void:
	var c := cenario
	var tam := c.tamanho_maquina
	var s := signf(c.lado_maquinas)
	var x := s * (_alambrado.x - tam.z * 0.5 - 0.1)
	var frente := Vector3(-s, 0, 0)          # virada para a quadra
	var lateral := Vector3(0, 0, -1)
	# Garrafinhas: cores apagadas (o painel atrás é que brilha).
	var cores_garrafa := [Color(0.35, 0.42, 0.55), Color(0.55, 0.56, 0.62), Color(0.3, 0.28, 0.34),
		Color(0.45, 0.5, 0.44), Color(0.6, 0.42, 0.4)]
	for i in c.quantidade_maquinas:
		var z := c.z_primeira_maquina - i * (tam.x + 0.08)
		var centro := Vector3(x, tam.y * 0.5, z)
		# Corpo: X local = largura (ao longo de Z do mundo), Z local = profundidade.
		var base := Basis(lateral, Vector3.UP, frente)
		_props.caixa(Transform3D(base, centro), Vector3(tam.x, tam.y, tam.z), c.cor_corpo_maquina)
		var f := centro + frente * (tam.z * 0.5 + AFASTAMENTO_PAINEL)
		var vermelha := i == c.maquina_vermelha
		var cor_painel := c.cor_painel_vermelho if vermelha else c.cor_painel_frio
		# Painel iluminado (parte de cima) com fileiras de garrafinhas.
		var larg := tam.x * 0.82
		var alt := tam.y * 0.5
		var cy := tam.y * 0.66
		_quad_frente(_paineis, f, lateral, cy, larg, alt, frente, cor_painel)
		var bl := larg / (c.garrafas_por_linha * 1.6)
		for l in c.linhas_garrafas:
			var yl := cy - alt * 0.5 + alt * (l + 0.5) / c.linhas_garrafas
			for g in c.garrafas_por_linha:
				var off := (g + 0.5) / c.garrafas_por_linha - 0.5
				var cor: Color = cores_garrafa[_rng.randi() % cores_garrafa.size()]
				var pos := f + frente * AFASTAMENTO_PAINEL + lateral * (off * larg)
				_quad_frente(_paineis, pos, lateral, yl, bl, alt / c.linhas_garrafas * 0.55, frente, cor)
		# Faixa de baixo do painel (botões) e boca de saída escura.
		_quad_frente(_paineis, f, lateral, tam.y * 0.36, larg, tam.y * 0.04, frente, cor_painel * 0.8)
		_quad_frente(_props, f, lateral, tam.y * 0.15, larg * 0.7, tam.y * 0.1, frente, c.cor_ferro)
	# Luzes omni na frente das máquinas (banham o chão de branco frio).
	var n_luzes := mini(c.luzes_maquinas, c.quantidade_maquinas)
	for k in n_luzes:
		var t := 0.5 if n_luzes == 1 else float(k) / (n_luzes - 1)
		var z_meio := c.z_primeira_maquina - t * (c.quantidade_maquinas - 1) * (tam.x + 0.08)
		var luz := OmniLight3D.new()
		luz.name = "LuzMaquina%d" % k
		luz.position = Vector3(x + frente.x * (tam.z * 0.5 + 1.0), tam.y * 0.5, z_meio)
		var vermelha := k == n_luzes - 1 and c.maquina_vermelha >= 0 and n_luzes == c.quantidade_maquinas
		luz.light_color = c.cor_painel_vermelho if vermelha else c.cor_painel_frio
		luz.light_energy = c.energia_luz_maquina
		luz.omni_range = c.alcance_luz_maquina
		luz.shadow_enabled = false
		add_child(luz)
		luzes_maquinas.append(luz)


## Quad vertical virado para `frente`, centrado em (centro.x/z, y), largura ao longo de `lateral`.
func _quad_frente(m: MalhaCenario, centro: Vector3, lateral: Vector3, y: float, larg: float, alt: float,
		frente: Vector3, cor: Color) -> void:
	var c := Vector3(centro.x, y, centro.z)
	var du := lateral * (larg * 0.5)
	var dv := Vector3.UP * (alt * 0.5)
	m.quad(c - du - dv, c + du - dv, c + du + dv, c - du + dv, frente, cor)


# ---------------------------------------------------------------- banco e mochilas

func _criar_banco_e_mochilas() -> void:
	var c := cenario
	var s := -signf(c.lado_maquinas)
	var x := s * (_alambrado.x - 0.6)
	var dentro := -s
	var comp := c.comprimento_banco
	var alt_assento := 0.45
	# Assento, encosto e pés.
	_props.caixa(Transform3D(Basis(), Vector3(x, alt_assento, c.z_banco)), Vector3(0.42, 0.05, comp), c.cor_banco)
	_props.caixa(Transform3D(Basis(), Vector3(x - dentro * 0.2, alt_assento + 0.28, c.z_banco)),
		Vector3(0.04, 0.3, comp), c.cor_banco)
	for k: float in [-0.42, 0.42]:
		_props.caixa(Transform3D(Basis(), Vector3(x, alt_assento * 0.5, c.z_banco + k * comp)),
			Vector3(0.4, alt_assento, 0.05), c.cor_ferro)
		_props.caixa(Transform3D(Basis(), Vector3(x - dentro * 0.2, alt_assento + 0.15, c.z_banco + k * comp)),
			Vector3(0.05, 0.3, 0.05), c.cor_ferro)
	# Mochilas: corpo + bolso da frente + aba, uma em cima do banco e as outras no chão.
	for i in c.quantidade_mochilas:
		var cor: Color = c.cores_mochilas[i % c.cores_mochilas.size()] if c.cores_mochilas.size() > 0 else c.cor_banco
		var no_banco := i == 0
		var y0 := alt_assento + 0.025 if no_banco else 0.0
		var px := x if no_banco else x + dentro * (0.55 + _rng.randf_range(0.0, 0.3))
		var pz := c.z_banco + (comp * 0.25 if no_banco else _rng.randf_range(-comp * 0.5, comp * 0.5))
		var giro := Basis(Vector3.UP, _rng.randf_range(-PI, PI))
		if not no_banco and i % 2 == 0:
			# Mochila caída de lado.
			giro = giro * Basis(Vector3.RIGHT, PI * 0.5)
			y0 += 0.11
		var t := Transform3D(giro, Vector3(px, y0, pz))
		_props.caixa(t * Transform3D(Basis(), Vector3(0, 0.22, 0)), Vector3(0.32, 0.44, 0.2), cor, false)
		_props.caixa(t * Transform3D(Basis(), Vector3(0, 0.14, 0.12)), Vector3(0.24, 0.2, 0.06), cor * 0.85, false)
		_props.caixa(t * Transform3D(Basis(), Vector3(0, 0.42, 0.02)), Vector3(0.3, 0.06, 0.22), cor * 0.9, false)


# ---------------------------------------------------------------- rio

func _criar_rio() -> void:
	var c := cenario
	var meia_ext := c.extensao_rio * 0.5
	var y_agua := -c.profundidade_agua
	var z_outra := _z_rio - c.largura_rio
	# Mureta na beira, paredões das duas margens e o chão da outra margem.
	# Meio-fio baixo + guarda-corpo de grade (postes e dois trilhos) só na parte perto da quadra.
	_props.caixa(Transform3D(Basis(), Vector3(0, c.altura_meio_fio * 0.5, _z_rio + 0.15)),
		Vector3(c.extensao_rio, c.altura_meio_fio, 0.3), c.cor_mureta)
	var meia_grade := _alambrado.x + c.margem_chao
	var n_grade := ceili(meia_grade * 2.0 / c.espaco_postes_grade)
	for k in n_grade + 1:
		var px := -meia_grade + k * c.espaco_postes_grade
		_props.caixa(Transform3D(Basis(), Vector3(px, c.altura_mureta * 0.5, _z_rio + 0.15)),
			Vector3(ESPESSURA_TRILHO, c.altura_mureta, ESPESSURA_TRILHO), c.cor_ferro)
	for y: float in [c.altura_mureta, c.altura_mureta * 0.55]:
		_props.caixa(Transform3D(Basis(), Vector3(0, y, _z_rio + 0.15)),
			Vector3(meia_grade * 2.0, ESPESSURA_TRILHO, ESPESSURA_TRILHO), c.cor_ferro)
	_props.quad(Vector3(-meia_ext, y_agua, _z_rio), Vector3(meia_ext, y_agua, _z_rio),
		Vector3(meia_ext, 0, _z_rio), Vector3(-meia_ext, 0, _z_rio), Vector3.FORWARD, c.cor_mureta * 0.8)
	_props.quad(Vector3(-meia_ext, y_agua, z_outra), Vector3(meia_ext, y_agua, z_outra),
		Vector3(meia_ext, 0, z_outra), Vector3(-meia_ext, 0, z_outra), Vector3.BACK, c.cor_mureta * 0.8)
	_props.quad(Vector3(-meia_ext, 0, z_outra - c.extensao_rio * 0.5), Vector3(meia_ext, 0, z_outra - c.extensao_rio * 0.5),
		Vector3(meia_ext, 0, z_outra), Vector3(-meia_ext, 0, z_outra), Vector3.UP, c.cor_concreto_fora * 0.8)

	var m := MalhaCenario.new()
	m.quad(Vector3(-meia_ext, y_agua, z_outra), Vector3(meia_ext, y_agua, z_outra),
		Vector3(meia_ext, y_agua, _z_rio), Vector3(-meia_ext, y_agua, _z_rio), Vector3.UP, Color.WHITE)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/cenario_agua.gdshader")
	mat.set_shader_parameter("cor_funda", c.cor_agua_funda)
	mat.set_shader_parameter("cor_zenite", c.cor_ceu_zenite)
	mat.set_shader_parameter("cor_meio", c.cor_ceu_meio)
	mat.set_shader_parameter("cor_horizonte", c.cor_ceu_horizonte)
	mat.set_shader_parameter("altura_faixa_quente", c.altura_faixa_quente)
	mat.set_shader_parameter("altura_meio", c.altura_meio)
	mat.set_shader_parameter("velocidade", c.velocidade_ondas)
	mat.set_shader_parameter("escala", c.escala_ondas)
	mat.set_shader_parameter("forca", c.forca_ondas)
	var agua := _instancia("Rio", m.gerar(), mat)
	agua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- prédios

func _criar_predios() -> void:
	var c := cenario
	var n := c.predios_por_fileira
	var d_fundo := c.distancia_predios_fundo
	var d_lat := c.distancia_predios_lateral
	# Atrás do jogador (+Z): duas fileiras, a de trás mais alta.
	_fileira(Vector3(-d_lat, 0, d_fundo), Vector3(d_lat, 0, d_fundo), Vector3.FORWARD, n, 1.0)
	_fileira(Vector3(-d_lat * 1.6, 0, d_fundo + 22.0), Vector3(d_lat * 1.6, 0, d_fundo + 22.0), Vector3.FORWARD, n, 1.4)
	# Laterais (do rio até atrás do jogador).
	for s: float in [-1.0, 1.0]:
		_fileira(Vector3(s * d_lat, 0, -quadra.meio_comprimento() * 0.5), Vector3(s * d_lat, 0, d_fundo - 8.0),
			Vector3(-s, 0, 0), n / 2, 0.9)
	# Outra margem do rio: fileira longa + fileira de trás mais alta.
	var z_outra := _z_rio - c.largura_rio
	var meia := c.extensao_rio * 0.3
	_fileira(Vector3(-meia, 0, z_outra - 12.0), Vector3(meia, 0, z_outra - 12.0), Vector3.BACK,
		c.predios_outra_margem, 0.6)
	_fileira(Vector3(-meia * 1.3, 0, z_outra - 45.0), Vector3(meia * 1.3, 0, z_outra - 45.0), Vector3.BACK,
		c.predios_outra_margem, 1.1)


## Fileira de `n` prédios de `a` até `b`, fachada virada para `frente`. `escala_altura` deixa mais altos.
func _fileira(a: Vector3, b: Vector3, frente: Vector3, n: int, escala_altura: float) -> void:
	var c := cenario
	if n <= 0:
		return
	var dir := (b - a).normalized()
	var comp := a.distance_to(b)
	var passo := comp / n
	var base := Basis(dir, Vector3.UP, frente) if dir.cross(Vector3.UP).dot(frente) < 0.0 \
		else Basis(-dir, Vector3.UP, frente)
	for i in n:
		var larg := minf(_rng.randf_range(c.largura_predio_min, c.largura_predio_max), passo * 1.1)
		var alt := _rng.randf_range(c.altura_predio_min, c.altura_predio_max) * escala_altura
		var prof := _rng.randf_range(c.largura_predio_min, c.largura_predio_max)
		var centro := a + dir * (passo * (i + 0.5) + _rng.randf_range(-0.15, 0.15) * passo) \
			- frente * prof * 0.5 + Vector3.UP * alt * 0.5
		var cor := c.cor_predio_a.lerp(c.cor_predio_b, _rng.randf())
		cor.a = _rng.randf()   # semente das janelas
		_predios.caixa(Transform3D(base, centro), Vector3(larg, alt, prof), cor, true, true)


# ---------------------------------------------------------------- torcida e halos

## Torcida em pé nas laterais, fora do alambrado: degraus baixos com silhuetas (corpo + cabeça).
## Usa sorteio próprio para não mexer na posição dos prédios.
func _criar_torcida() -> void:
	var e := efeitos
	if e.fileiras_torcida <= 0 or e.torcedores_por_fileira <= 0 or e.cores_torcida.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = cenario.semente + 101
	var meio_z := _zona.y * 0.8
	for s: float in [-1.0, 1.0]:
		var para_dentro := -s
		for fila in e.fileiras_torcida:
			var x := s * (_alambrado.x + e.afastamento_torcida + fila * 1.1)
			var degrau := e.degrau_torcida * (fila + 1)
			# Degrau (banco corrido) sob a fileira.
			_props.caixa(Transform3D(Basis(), Vector3(x, degrau * 0.5, 0)),
				Vector3(1.0, degrau, meio_z * 2.0), cenario.cor_concreto_fora)
			for i in e.torcedores_por_fileira:
				if rng.randf() < 0.18:
					continue  # lugar vazio
				var z := lerpf(-meio_z, meio_z, (i + rng.randf_range(0.2, 0.8)) / e.torcedores_por_fileira)
				var alt := e.altura_torcedor * rng.randf_range(0.88, 1.08)
				var cor: Color = e.cores_torcida[rng.randi() % e.cores_torcida.size()]
				cor.a = rng.randf()  # fase do balanço
				var giro := Basis(Vector3.UP, rng.randf_range(-0.35, 0.35) + (PI * 0.5) * para_dentro)
				var base := Vector3(x, degrau, z)
				_torcida.caixa(Transform3D(giro, base + Vector3.UP * alt * 0.36),
					Vector3(0.28, alt * 0.72, 0.5), cor)
				_torcida.caixa(Transform3D(giro, base + Vector3.UP * alt * 0.86),
					Vector3(0.24, 0.26, 0.24), cor.lightened(0.12))


## Cone de luz de cada lâmpada até o chão, um pouco inclinado para a quadra (todos numa malha só).
func _criar_feixes() -> void:
	var lados := maxi(efeitos.lados_feixe, 3)
	for topo in _pontas_luz:
		var chao := Vector3(topo.x * (1.0 - efeitos.inclinacao_feixe), 0.0, topo.z)
		for j in lados:
			var a0 := TAU * j / lados
			var a1 := TAU * (j + 1) / lados
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var u0 := float(j) / lados
			var u1 := float(j + 1) / lados
			_feixes.quad(topo + d0 * RAIO_FEIXE_LAMPADA, topo + d1 * RAIO_FEIXE_LAMPADA,
				chao + d1 * efeitos.raio_feixe_chao, chao + d0 * efeitos.raio_feixe_chao,
				(d0 + d1).normalized(), Color.WHITE,
				PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)]))


## Halo suave em cada lâmpada acesa (um quad por poste, todos numa malha só).
func _criar_halos() -> void:
	for p in _pontas_luz:
		_halos.quad(p, p, p, p, Vector3.UP, Color.WHITE)


# ---------------------------------------------------------------- finalização

func _finalizar_malhas() -> void:
	var c := cenario
	var mat_props := StandardMaterial3D.new()
	mat_props.vertex_color_use_as_albedo = true
	mat_props.roughness = 0.85
	_instancia("Objetos", _props.gerar(), mat_props)

	_mat_lampadas = StandardMaterial3D.new()
	_mat_lampadas.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_lampadas.vertex_color_use_as_albedo = true
	var lamp := _instancia("Lampadas", _lampadas.gerar(), _mat_lampadas)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	definir_luzes(1.0)
	_criar_halos()
	if not _halos.vazia():
		var mat_halo := ShaderMaterial.new()
		mat_halo.shader = load("res://shaders/cenario_halo.gdshader")
		mat_halo.set_shader_parameter("cor", efeitos.cor_halo)
		mat_halo.set_shader_parameter("tamanho", efeitos.tamanho_halo)
		var halo := _instancia("HalosPostes", _halos.gerar(), mat_halo)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.extra_cull_margin = efeitos.tamanho_halo
	if efeitos.feixes_luz:
		_criar_feixes()
	if not _feixes.vazia():
		var mat_feixe := ShaderMaterial.new()
		mat_feixe.shader = load("res://shaders/cenario_feixe.gdshader")
		mat_feixe.set_shader_parameter("cor", efeitos.cor_feixe)
		mat_feixe.set_shader_parameter("brilho_poeira", efeitos.brilho_poeira_feixe)
		var feixe := _instancia("FeixesPostes", _feixes.gerar(), mat_feixe)
		feixe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _torcida.vazia():
		var mat_torcida := ShaderMaterial.new()
		mat_torcida.shader = load("res://shaders/cenario_torcida.gdshader")
		mat_torcida.set_shader_parameter("balanco", efeitos.balanco_torcida)
		mat_torcida.set_shader_parameter("velocidade", efeitos.vel_balanco_torcida)
		var tor := _instancia("Torcida", _torcida.gerar(), mat_torcida)
		tor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tor.extra_cull_margin = efeitos.balanco_torcida + 1.0

	_mat_paineis = StandardMaterial3D.new()
	_mat_paineis.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_paineis.vertex_color_use_as_albedo = true
	_mat_paineis.albedo_color = Color.WHITE * c.energia_emissao_maquina
	var pain := _instancia("PaineisMaquinas", _paineis.gerar(), _mat_paineis)
	pain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat_predios := ShaderMaterial.new()
	mat_predios.shader = load("res://shaders/cenario_predios.gdshader")
	mat_predios.set_shader_parameter("cor_janela_apagada", c.cor_janela_apagada)
	mat_predios.set_shader_parameter("cor_janela_quente", c.cor_janela_quente)
	mat_predios.set_shader_parameter("cor_janela_fria", c.cor_janela_fria)
	mat_predios.set_shader_parameter("fracao_acesas", c.fracao_janelas_acesas)
	mat_predios.set_shader_parameter("fracao_quentes", c.fracao_janelas_quentes)
	mat_predios.set_shader_parameter("energia_janela", c.energia_janela)
	mat_predios.set_shader_parameter("tamanho_andar", c.tamanho_andar)
	var pred := _instancia("Predios", _predios.gerar(), mat_predios)
	# Longe demais para o mapa de sombra (40 m): não projeta, economiza.
	pred.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _instancia(nome: String, malha: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nome
	mi.mesh = malha
	mi.material_override = mat
	mi.layers = CAMADA_CENARIO
	add_child(mi)
	return mi
