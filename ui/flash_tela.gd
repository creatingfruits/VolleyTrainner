## Clarão de tela inteira bem curto (destaque do ponto / bloqueio quebrado): um retângulo claro
## que cai rápido. Não pega toque. Suave de propósito (sem brilho colorido exagerado).
class_name FlashTela
extends ColorRect

## Duração (s) e opacidade máxima do clarão do ponto nosso; os outros multiplicam.
@export var duracao := 0.28
const ALFA_PONTO := 0.2
const ALFA_QUEBRADO := 0.12
const COR := Color(0.95, 0.96, 0.98, 1.0)

var _idade := 0.0
var _alfa := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color(COR, 0.0)
	visible = false


func disparar(alfa: float) -> void:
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
	if _idade >= duracao:
		visible = false
		return
	var t := _idade / duracao
	color = Color(COR, _alfa * (1.0 - t) * (1.0 - t))
