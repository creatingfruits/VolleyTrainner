## Leitura da trajetória da bola por um bot: simula uma cópia da física uma vez
## (depois do tempo de reação) e guarda as posições a cada passo até cair no chão.
## As consultas (onde a bola passa numa altura, quando chega) usam essas amostras.
class_name LeituraBola
extends RefCounted

## pos[i] = posição da bola no instante t0 + i·dt.
var pos := PackedVector3Array()
var n := 0
var dt := 1.0 / 120.0
var t0 := 0.0
var caiu := false
var valida := false
var _sim: FisicaBola


func ler(fisica: FisicaBola, relogio: float, max_tempo := 4.0) -> void:
	if _sim == null:
		_sim = FisicaBola.new(fisica.cfg, fisica.quadra)
	_sim.copiar_de(fisica)
	dt = fisica.cfg.dt_fisica
	var max_n := int(max_tempo / dt) + 1
	if pos.size() < max_n:
		pos.resize(max_n)
	pos[0] = _sim.posicao
	n = 1
	caiu = false
	while n < max_n:
		_sim.passo(dt)
		pos[n] = _sim.posicao
		n += 1
		if _sim.teve_evento(FisicaBola.Evento.TOCOU_CHAO):
			caiu = true
			break
	t0 = relogio
	valida = true


func indice(relogio: float) -> int:
	return clampi(int((relogio - t0) / dt), 0, n - 1)


func tempo(i: int) -> float:
	return t0 + i * dt


func ponto_queda() -> Vector3:
	return pos[n - 1]


func tempo_queda() -> float:
	return tempo(n - 1)


func descendo(i: int) -> bool:
	return i > 0 and pos[i].y < pos[i - 1].y


## Primeira amostra a partir de 'desde' em que a bola, descendo, está na altura 'h' ou abaixo.
## Devolve -1 se não houver.
func indice_descendo_ate(h: float, desde: int) -> int:
	for i in range(maxi(desde, 1), n):
		if pos[i].y <= h and descendo(i):
			return i
	return -1


## Como indice_descendo_ate, mas só conta amostras no lado 'lado' a mais de 'folga_rede' m da rede.
func indice_descendo_no_lado(h: float, desde: int, lado: int, folga_rede := 0.2) -> int:
	for i in range(maxi(desde, 1), n):
		var p := pos[i]
		if p.y <= h and descendo(i) and p.z * lado >= folga_rede:
			return i
	return -1


## Amostra de maior altura a partir de 'desde'.
func indice_apice(desde: int) -> int:
	var melhor := clampi(desde, 0, n - 1)
	for i in range(melhor, n):
		if pos[i].y > pos[melhor].y:
			melhor = i
	return melhor


## A bola passa pelo lado 'lado' em algum momento a partir de 'desde'?
func passa_no_lado(lado: int, desde: int) -> bool:
	for i in range(maxi(desde, 0), n):
		if pos[i].z * lado > 0.0:
			return true
	return false
