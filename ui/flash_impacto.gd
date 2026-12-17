## Clarão rápido no ponto de contato (cortada, bloqueio, saque forte): estrelinha branca
## com miolo redondo que cresce e some em ~0,15 s. Nítido (camada da bola), sempre por cima.
class_name FlashImpacto
extends Node3D

## Duração (s), tamanho na tela no começo/fim (multiplica PIXEL) e tamanho por intensidade.
@export var duracao := 0.15
const ESCALA_INICIAL := 0.55
const ESCALA_FINAL := 1.25
const ESCALA_MIN_INTENSIDADE := 0.6
## Curva do crescimento (<1 = abre rápido e freia).
const CURVA_CRESCER := 0.4
## Pixel do sprite (tamanho em m de cada pixel da textura; NÃO é tamanho fixo na tela:
## perto do jogador o clarão fica maior, como deve ser).
const PIXEL := 0.012
## Arte: lado da textura (px), número de pontas, raio do miolo e das pontas (fração do lado/2).
const LADO_PX := 64
const PONTAS := 8
const RAIO_MIOLO := 0.38
const RAIO_PONTA := 1.0
## Largura da ponta junto ao miolo (rad, metade).
const ABERTURA_PONTA := 0.2
## Giro aleatório máximo a cada disparo (rad), para não ficar repetitivo.
const GIRO_MAX := 0.4

static var _textura: ImageTexture

var _sprite: Sprite3D
var _idade := 0.0
var _intensidade := 1.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_criar_textura()
	_sprite = Sprite3D.new()
	_sprite.texture = _textura
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.no_depth_test = true
	_sprite.shaded = false
	_sprite.double_sided = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_sprite.pixel_size = PIXEL
	_sprite.layers = DesenhoChao.camada_nitida()
	_sprite.render_priority = DesenhoChao.PRIORIDADE + 6
	add_child(_sprite)
	visible = false


## `intensidade` 0..1 (0 = toque leve, 1 = cortada forte).
func disparar(ponto: Vector3, intensidade: float) -> void:
	DesenhoChao.posicionar(self, ponto)
	_intensidade = lerpf(ESCALA_MIN_INTENSIDADE, 1.0, clampf(intensidade, 0.0, 1.0))
	_sprite.rotation.z = _rng.randf_range(-GIRO_MAX, GIRO_MAX)
	_idade = 0.0
	visible = true
	avancar(0.0)


func _process(dt: float) -> void:
	if visible:
		avancar(dt)


## Avança a animação (chamado pelo _process; público para testes).
func avancar(dt: float) -> void:
	_idade += dt
	if _idade >= duracao:
		visible = false
		return
	var t := _idade / duracao
	var s := lerpf(ESCALA_INICIAL, ESCALA_FINAL, ease(t, CURVA_CRESCER)) * _intensidade
	_sprite.scale = Vector3(s, s, 1.0)
	_sprite.modulate.a = 1.0 - t * t


## Estrela branca: miolo redondo + pontas finas (bordas suaves). Feita uma vez só.
static func _criar_textura() -> void:
	if _textura != null:
		return
	var img := Image.create(LADO_PX, LADO_PX, false, Image.FORMAT_RGBA8)
	var c := LADO_PX / 2.0
	for y in LADO_PX:
		for x in LADO_PX:
			var v := Vector2(x + 0.5 - c, y + 0.5 - c) / c
			var r := v.length()
			var ang := fposmod(v.angle(), TAU / PONTAS) - TAU / PONTAS / 2.0
			# Ponta: largura cai linearmente do miolo até o raio da ponta.
			var frac := clampf((r - RAIO_MIOLO) / (RAIO_PONTA - RAIO_MIOLO), 0.0, 1.0)
			var na_ponta := ABERTURA_PONTA * (1.0 - frac) - absf(ang)
			var d := maxf((RAIO_MIOLO - r) * c, na_ponta * r * c)
			if r > RAIO_PONTA:
				d = -1.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(d + 0.5, 0.0, 1.0)))
	_textura = ImageTexture.create_from_image(img)
