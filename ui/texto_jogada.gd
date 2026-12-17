## Texto curto da jogada ("FINTA!", "BLOQUEIO QUEBRADO!", "2ª BOLA!") que nasce no ponto de contato,
## dá um pulinho, sobe um pouco e some. Tamanho fixo na tela (lê igual perto e longe), nítido,
## sempre visível. Um Label3D reaproveitado (nada é criado a cada texto).
class_name TextoJogada
extends Node3D

const FONTE := 38
const PIXEL := 0.0017
## Tempo total (s), entrada com pulinho (s), quanto passa do tamanho (fração) e sumiço no fim (s).
@export var duracao := 0.95
const TEMPO_ENTRADA := 0.14
const EXAGERO_ENTRADA := 0.35
const TEMPO_SUMIR := 0.25
## Quanto o texto sobe (m) até o fim.
const SUBIDA := 0.55
## Escala mínima no começo (0 some o rótulo de vez).
const ESCALA_MIN := 0.05

var _rotulo: Label3D
var _idade := 0.0


func _init() -> void:
	_rotulo = DesenhoChao.criar_rotulo(FONTE, PIXEL, DesenhoChao.COR_OURO)
	_rotulo.render_priority = OndaImpacto.PRIORIDADE + 2
	_rotulo.outline_render_priority = OndaImpacto.PRIORIDADE + 1
	add_child(_rotulo)
	visible = false


func mostrar(texto: String, ponto: Vector3, cor: Color) -> void:
	DesenhoChao.posicionar(self, ponto)
	_rotulo.text = texto
	_rotulo.modulate = cor
	_idade = 0.0
	visible = true
	avancar(0.0)


func texto() -> String:
	return _rotulo.text


func _process(dt: float) -> void:
	if visible:
		avancar(dt)


## Avança a animação (chamado pelo _process; público para testes).
func avancar(dt: float) -> void:
	_idade += dt
	if _idade >= duracao:
		visible = false
		return
	var entrada := clampf(_idade / TEMPO_ENTRADA, 0.0, 1.0)
	var s := lerpf(ESCALA_MIN, 1.0 + EXAGERO_ENTRADA * sin(entrada * PI), ease(entrada, 0.5))
	_rotulo.scale = Vector3.ONE * maxf(s, ESCALA_MIN)
	_rotulo.position.y = SUBIDA * ease(_idade / duracao, 0.4)
	_rotulo.modulate.a = clampf((duracao - _idade) / TEMPO_SUMIR, 0.0, 1.0)
