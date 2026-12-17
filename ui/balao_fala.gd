## Balão de fala curto acima de um atleta ("MINHA!", "VAI!", "BOA!", "FORA!"). Segue o pai
## (põe como filho do corpo do bot). Montado com 4 sprites (ponta esquerda, meio, ponta direita,
## rabinho) + um Label3D, todos com tamanho fixo na tela e deslocamento em pixels — assim o balão
## estica com o texto sem gerar imagem nova. Aparece com um pulinho e some sozinho.
class_name BalaoFala
extends Node3D

## Altura da PONTA do rabinho acima da origem do corpo (pés), em m: o balão cresce para cima
## a partir dela (não cobre a etiqueta do AnelTime, que fica mais embaixo).
@export var altura := 2.4
## Cores: fundo claro, borda e texto azul-marinho (quem chama pode trocar a cor do texto).
@export var cor_fundo := DesenhoChao.COR_BRANCO
@export var cor_texto := DesenhoChao.COR_MARINHO
## Medidas da arte, em pixels da textura (o tamanho na tela vem de PIXEL).
const ALTURA_PX := 56
const BORDA_PX := 3
const LARGURA_MEIO_MAX := 512
const RABO_LARGURA_PX := 28
const RABO_ALTURA_PX := 18
const FONTE := 30
## Tamanho na tela (tamanho fixo: lê igual perto e longe).
const PIXEL := 0.0017
## Animação: entrada com pulinho (s, quanto passa do tamanho final) e sumiço no fim (s).
const TEMPO_ENTRADA := 0.16
const EXAGERO_ENTRADA := 0.18
const TEMPO_SUMIR := 0.2
## Escala mínima (tamanho zero some com o sprite de vez).
const ESCALA_MIN := 0.01
const PRIORIDADE := DesenhoChao.PRIORIDADE + 4

static var _tex_ponta: ImageTexture
static var _tex_meio: ImageTexture
static var _tex_rabo: ImageTexture

var _esq: Sprite3D
var _meio: Sprite3D
var _dir: Sprite3D
var _rabo: Sprite3D
var _texto: Label3D
## Sprites + texto (tipos diferentes, mas todos têm pixel_size e modulate).
var _pecas: Array[GeometryInstance3D] = []
var _idade := 0.0
var _duracao := 0.0


func _init() -> void:
	_criar_texturas()
	_esq = _criar_sprite(_tex_ponta)
	_meio = _criar_sprite(_tex_meio)
	_dir = _criar_sprite(_tex_ponta)
	_rabo = _criar_sprite(_tex_rabo)
	_esq.region_enabled = true
	_dir.region_enabled = true
	_meio.region_enabled = true
	_esq.region_rect = Rect2(0, 0, ALTURA_PX / 2.0, ALTURA_PX)
	_dir.region_rect = Rect2(ALTURA_PX / 2.0, 0, ALTURA_PX / 2.0, ALTURA_PX)
	# O rabinho fica colado embaixo do balão, por cima da borda (cobre a linha), com a ponta
	# na origem do nó; o balão fica todo acima dela.
	_rabo.offset = Vector2(0, RABO_ALTURA_PX / 2.0)
	_rabo.render_priority = PRIORIDADE + 1
	_texto = Label3D.new()
	_texto.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_texto.fixed_size = true
	_texto.no_depth_test = true
	_texto.font_size = FONTE
	_texto.outline_size = 0
	_texto.layers = DesenhoChao.camada_nitida()
	_texto.render_priority = PRIORIDADE + 2
	_pecas.append_array([_esq, _meio, _dir, _rabo, _texto])
	for p in _pecas:
		add_child(p)
	visible = false


func falar(texto: String, duracao := 1.2) -> void:
	position.y = altura
	_texto.text = texto
	_texto.modulate = cor_texto
	var fonte := _texto.font if _texto.font != null else ThemeDB.fallback_font
	var largura := minf(fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, FONTE).x,
		LARGURA_MEIO_MAX)
	_meio.region_rect = Rect2(0, 0, largura, ALTURA_PX)
	var lado := (largura + ALTURA_PX / 2.0) / 2.0
	var y := _centro_balao()
	_esq.offset = Vector2(-lado, y)
	_dir.offset = Vector2(lado, y)
	_meio.offset = Vector2(0, y)
	_texto.offset = Vector2(0, y)
	for p in [_esq, _meio, _dir, _rabo]:
		(p as Sprite3D).modulate = cor_fundo
	_idade = 0.0
	_duracao = duracao
	visible = true
	avancar(0.0)


func esconder() -> void:
	visible = false


func _process(dt: float) -> void:
	if visible:
		avancar(dt)


## Avança a animação (chamado pelo _process; público para testes).
func avancar(dt: float) -> void:
	_idade += dt
	if _idade >= _duracao:
		esconder()
		return
	var t := clampf(_idade / TEMPO_ENTRADA, 0.0, 1.0)
	# Pulinho: passa um pouco do tamanho final e volta (seno no meio da entrada).
	var escala := t + EXAGERO_ENTRADA * sin(t * PI)
	var alfa := clampf((_duracao - _idade) / TEMPO_SUMIR, 0.0, 1.0)
	for p: Variant in _pecas:
		p.pixel_size = PIXEL * maxf(escala, ESCALA_MIN)
		p.modulate.a = alfa


## Altura (px) do centro do balão acima da ponta do rabinho.
static func _centro_balao() -> float:
	return RABO_ALTURA_PX - BORDA_PX + ALTURA_PX / 2.0


func _criar_sprite(tex: Texture2D) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.fixed_size = true
	s.no_depth_test = true
	s.shaded = false
	s.double_sided = true
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	s.pixel_size = PIXEL
	s.layers = DesenhoChao.camada_nitida()
	s.render_priority = PRIORIDADE
	return s


## Texturas brancas (a cor vem do modulate) com borda escura; feitas uma vez só, no primeiro uso.
static func _criar_texturas() -> void:
	if _tex_ponta != null:
		return
	var borda := DesenhoChao.COR_MARINHO
	var r := ALTURA_PX / 2.0
	var img := Image.create(ALTURA_PX, ALTURA_PX, false, Image.FORMAT_RGBA8)
	for y in ALTURA_PX:
		for x in ALTURA_PX:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			img.set_pixel(x, y, _pixel_borda(r - d, borda))
	_tex_ponta = ImageTexture.create_from_image(img)
	img = Image.create(LARGURA_MEIO_MAX, ALTURA_PX, false, Image.FORMAT_RGBA8)
	for y in ALTURA_PX:
		var dentro := minf(y + 0.5, ALTURA_PX - y - 0.5)
		var c := _pixel_borda(dentro, borda)
		for x in LARGURA_MEIO_MAX:
			img.set_pixel(x, y, c)
	_tex_meio = ImageTexture.create_from_image(img)
	img = Image.create(RABO_LARGURA_PX, RABO_ALTURA_PX, false, Image.FORMAT_RGBA8)
	var meia := RABO_LARGURA_PX / 2.0
	for y in RABO_ALTURA_PX:
		for x in RABO_LARGURA_PX:
			# Triângulo apontando para baixo: distância até as duas laterais inclinadas.
			var largura_linha := meia * (1.0 - (y + 0.5) / RABO_ALTURA_PX)
			var d := largura_linha - absf(x + 0.5 - meia)
			# As BORDA_PX linhas de cima ficam brancas (emendam com o balão, sem linha).
			var c := _pixel_borda(d, borda)
			if y < BORDA_PX and d > 0.0:
				c = Color.WHITE
			img.set_pixel(x, y, c)
	_tex_rabo = ImageTexture.create_from_image(img)


## Cor de um pixel a `d` px da beirada (d>0 = dentro): branco no miolo, borda escura, fora transparente.
static func _pixel_borda(d: float, borda: Color) -> Color:
	if d <= 0.0:
		return Color(0, 0, 0, 0)
	var cobertura := clampf(d, 0.0, 1.0)
	var miolo := clampf(d - BORDA_PX, 0.0, 1.0)
	var c := borda.lerp(Color.WHITE, miolo)
	c.a = cobertura
	return c
