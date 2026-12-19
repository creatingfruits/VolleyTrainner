## Fôlego do jogador (1 = descansado, 0 = esgotado): barra pequena no canto da tela que fica
## verde, amarela e vermelha conforme o cansaço aumenta nos rallies longos.
class_name BarraFolego
extends Control

const TAMANHO := Vector2(170, 12)
const COR_CHEIO := Color("5ce07a")
const COR_MEIO := Color("ffd23f")
const COR_VAZIO := Color("ff5a4a")
const COR_FUNDO := Color(0.05, 0.07, 0.13, 0.7)
const FONTE := 14

var _valor := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = TAMANHO + Vector2(0, FONTE + 4)
	size = custom_minimum_size


func definir(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if absf(v - _valor) > 0.002:
		_valor = v
		queue_redraw()


func cor() -> Color:
	return COR_VAZIO.lerp(COR_MEIO, _valor * 2.0) if _valor < 0.5 else COR_MEIO.lerp(COR_CHEIO, (_valor - 0.5) * 2.0)


func _draw() -> void:
	var fonte := get_theme_default_font()
	draw_string_outline(fonte, Vector2(0, FONTE), "FÔLEGO", HORIZONTAL_ALIGNMENT_LEFT, -1, FONTE, 4, Color("0d1222"))
	draw_string(fonte, Vector2(0, FONTE), "FÔLEGO", HORIZONTAL_ALIGNMENT_LEFT, -1, FONTE, cor())
	var y := FONTE + 4.0
	draw_rect(Rect2(Vector2(0, y), TAMANHO), COR_FUNDO)
	draw_rect(Rect2(Vector2(0, y), Vector2(TAMANHO.x * _valor, TAMANHO.y)), cor())
