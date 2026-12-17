## Tremor de câmera por "trauma" (técnica do GDC 2016, Squirrel Eiserloh): cada impacto soma
## trauma (0..1), que cai sozinho; o tremor usa trauma² com ruído suave (não treme como chiado).
## Uso por quadro, com o dt REAL (sem câmera lenta, para o tremor não durar demais):
##   olhos_cam.position = base + tremor.deslocamento(dt)
##   olhos_cam.rotation_degrees = base_rot + tremor.rotacao(dt)
## Os dois podem ser chamados no mesmo quadro: o tempo só avança uma vez por quadro.
class_name TremorCamera
extends RefCounted

## Trauma sugerido por evento (quem chama escolhe; aqui só como referência).
const TRAUMA_CORTADA := 0.35
const TRAUMA_BLOQUEIO := 0.5
const TRAUMA_SAQUE_FORTE := 0.2
## Quanto trauma some por segundo.
const QUEDA_POR_SEGUNDO := 1.6
## Deslocamento máximo (m) e giro máximo (graus: inclinar, virar, rolar) com trauma 1.
const DESLOC_MAX := Vector3(0.05, 0.04, 0.0)
const ROTACAO_MAX_GRAUS := Vector3(1.2, 1.2, 1.8)
## Velocidade do ruído (quanto o tremor "anda" por segundo).
const FREQUENCIA := 22.0
## Separação entre os canais do ruído (para cada eixo tremer diferente).
const SEPARACAO_CANAL := 37.0

var trauma := 0.0
var _tempo := 0.0
var _ruido := FastNoiseLite.new()
var _quadro := -1


func _init() -> void:
	_ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ruido.frequency = 1.0


func adicionar(valor: float) -> void:
	trauma = clampf(trauma + maxf(valor, 0.0), 0.0, 1.0)


func zerar() -> void:
	trauma = 0.0


## Avança o tempo e derruba o trauma (público para testes; normalmente use deslocamento/rotacao).
func avancar(dt: float) -> void:
	trauma = maxf(trauma - QUEDA_POR_SEGUNDO * dt, 0.0)
	_tempo += dt * FREQUENCIA


func deslocamento(dt: float) -> Vector3:
	_avancar_uma_vez(dt)
	var f := trauma * trauma
	if f <= 0.0:
		return Vector3.ZERO
	return Vector3(_canal(0) * DESLOC_MAX.x, _canal(1) * DESLOC_MAX.y, _canal(2) * DESLOC_MAX.z) * f


## Giro em graus (x = inclinar, y = virar, z = rolar).
func rotacao(dt: float) -> Vector3:
	_avancar_uma_vez(dt)
	var f := trauma * trauma
	if f <= 0.0:
		return Vector3.ZERO
	return Vector3(_canal(3) * ROTACAO_MAX_GRAUS.x, _canal(4) * ROTACAO_MAX_GRAUS.y,
		_canal(5) * ROTACAO_MAX_GRAUS.z) * f


func _avancar_uma_vez(dt: float) -> void:
	var q := Engine.get_process_frames()
	if q == _quadro:
		return
	_quadro = q
	avancar(dt)


func _canal(i: int) -> float:
	return _ruido.get_noise_2d(i * SEPARACAO_CANAL, _tempo)
