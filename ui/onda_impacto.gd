## Onda de impacto no ponto de contato: anel que se abre ("ondinha"/onda de choque) ou raios de
## velocidade (explosão de linhas). Um sprite só (billboard, nítido, sempre visível), textura
## feita uma vez e reaproveitada; quem usa mantém um pequeno banco de ondas (nada é criado por quadro).
class_name OndaImpacto
extends Node3D

enum Estilo { ANEL, RAIOS }

## Lado da textura (px); o sprite mede 1 m de lado na escala 1 (a escala é o diâmetro em m).
const LADO_PX := 96
## Anel: raio interno e externo (fração do raio) e suavidade das bordas (px).
const ANEL_INTERNO := 0.72
const ANEL_EXTERNO := 0.96
const SUAVIDADE_PX := 1.6
## Raios: quantidade, raio onde começam e terminam (fração) e largura angular (rad, metade) na base.
const RAIOS_QTD := 14
const RAIOS_INICIO := 0.28
const RAIOS_FIM := 0.98
const RAIOS_ABERTURA := 0.075
## Animação: começa nesta fração do diâmetro final; curva do crescimento (<1 = abre rápido e freia).
const ESCALA_INICIAL := 0.3
const CURVA_CRESCER := 0.35
## Giro aleatório máximo a cada disparo (rad) para não repetir o desenho.
const GIRO_MAX := 0.5
const PRIORIDADE := DesenhoChao.PRIORIDADE + 5

static var _tex_anel: ImageTexture
static var _tex_raios: ImageTexture

var _sprite: Sprite3D
var _idade := 0.0
var _duracao := 0.3
var _diametro := 1.0
var _alfa := 1.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_criar_texturas()
	_sprite = Sprite3D.new()
	_sprite.texture = _tex_anel
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.no_depth_test = true
	_sprite.shaded = false
	_sprite.double_sided = true
	_sprite.pixel_size = 1.0 / LADO_PX
	_sprite.layers = DesenhoChao.camada_nitida()
	_sprite.render_priority = PRIORIDADE
	add_child(_sprite)
	visible = false


## `diametro` em metros no fim; `alfa` 0..1 no começo.
func disparar(ponto: Vector3, cor: Color, estilo: Estilo, diametro: float, duracao: float,
		alfa := 0.9) -> void:
	DesenhoChao.posicionar(self, ponto)
	_sprite.texture = _tex_raios if estilo == Estilo.RAIOS else _tex_anel
	_sprite.modulate = Color(cor.r, cor.g, cor.b, alfa)
	_sprite.rotation.z = _rng.randf_range(-GIRO_MAX, GIRO_MAX)
	_diametro = diametro
	_duracao = maxf(duracao, 0.01)
	_alfa = alfa
	_idade = 0.0
	visible = true
	avancar(0.0)


func _process(dt: float) -> void:
	if visible:
		avancar(dt)


## Avança a animação (chamado pelo _process; público para testes).
func avancar(dt: float) -> void:
	_idade += dt
	if _idade >= _duracao:
		visible = false
		return
	var t := _idade / _duracao
	var s := lerpf(ESCALA_INICIAL, 1.0, ease(t, CURVA_CRESCER)) * _diametro
	_sprite.scale = Vector3(s, s, 1.0)
	_sprite.modulate.a = _alfa * (1.0 - t * t)


static func _criar_texturas() -> void:
	if _tex_anel != null:
		return
	var anel := Image.create(LADO_PX, LADO_PX, false, Image.FORMAT_RGBA8)
	var raios := Image.create(LADO_PX, LADO_PX, false, Image.FORMAT_RGBA8)
	var c := LADO_PX / 2.0
	for y in LADO_PX:
		for x in LADO_PX:
			var v := Vector2(x + 0.5 - c, y + 0.5 - c) / c
			var r := v.length()
			# Anel: distância (px) até a faixa [interno, externo].
			var d := maxf((ANEL_INTERNO - r) * c, (r - ANEL_EXTERNO) * c)
			anel.set_pixel(x, y, Color(1, 1, 1, clampf(0.5 - d / SUAVIDADE_PX, 0.0, 1.0)))
			# Raios: pontas finas que afinam para fora.
			var ang := fposmod(v.angle(), TAU / RAIOS_QTD) - TAU / RAIOS_QTD / 2.0
			var frac := clampf((r - RAIOS_INICIO) / (RAIOS_FIM - RAIOS_INICIO), 0.0, 1.0)
			var largura := RAIOS_ABERTURA * (1.0 - frac)
			var dr := (largura - absf(ang)) * r * c
			if r < RAIOS_INICIO or r > RAIOS_FIM:
				dr = -1.0
			raios.set_pixel(x, y, Color(1, 1, 1, clampf(dr + 0.5, 0.0, 1.0)))
	_tex_anel = ImageTexture.create_from_image(anel)
	_tex_raios = ImageTexture.create_from_image(raios)
