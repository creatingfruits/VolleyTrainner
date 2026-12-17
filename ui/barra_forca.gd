## Barra de força do saque: enche enquanto o botão SACAR está seguro.
## A faixa dourada é a força ideal do tipo de saque escolhido.
class_name BarraForca
extends Control

const COR_FUNDO := Color(0.08, 0.11, 0.18, 0.85)
const COR_BORDA := Color("c9cfe0")
const COR_FAIXA := Color("d9b45a")
const COR_CHEIA := Color(0.85, 0.88, 1.0)
const LARGURA := 34.0
const ALTURA := 260.0
const TAMANHO_TEXTO := 20

## Força atual (0–1) e faixa ideal (início, fim).
var forca := 0.0:
	set(v):
		forca = clampf(v, 0.0, 1.0)
		queue_redraw()
var zona := Vector2(0.6, 0.8):
	set(v):
		zona = v
		queue_redraw()
## Texto embaixo (ex.: velocidade em km/h).
var texto := "":
	set(v):
		texto = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(LARGURA, ALTURA)
	size = custom_minimum_size


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, Vector2(LARGURA, ALTURA))
	draw_rect(r, COR_FUNDO)
	var y0 := ALTURA * (1.0 - zona.y)
	var y1 := ALTURA * (1.0 - zona.x)
	draw_rect(Rect2(0, y0, LARGURA, y1 - y0), Color(COR_FAIXA, 0.45))
	var h := ALTURA * forca
	var dentro := forca >= zona.x and forca <= zona.y
	draw_rect(Rect2(4, ALTURA - h, LARGURA - 8, h), COR_FAIXA if dentro else COR_CHEIA)
	draw_rect(r, COR_BORDA, false, 2.0)
	draw_line(Vector2(-6, y0), Vector2(LARGURA + 6, y0), COR_FAIXA, 2.0)
	draw_line(Vector2(-6, y1), Vector2(LARGURA + 6, y1), COR_FAIXA, 2.0)
	if texto != "":
		var fonte := get_theme_default_font()
		var largura_txt := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAMANHO_TEXTO).x
		draw_string_outline(fonte, Vector2((LARGURA - largura_txt) * 0.5, ALTURA + 26), texto,
			HORIZONTAL_ALIGNMENT_LEFT, -1, TAMANHO_TEXTO, 6, Color("0d1222"))
		draw_string(fonte, Vector2((LARGURA - largura_txt) * 0.5, ALTURA + 26), texto,
			HORIZONTAL_ALIGNMENT_LEFT, -1, TAMANHO_TEXTO, COR_BORDA)
