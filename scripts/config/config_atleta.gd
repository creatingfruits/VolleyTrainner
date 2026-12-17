## Medidas e capacidades físicas de um atleta (o jogador ou um bot).
class_name ConfigAtleta
extends Resource

@export_group("Corpo")
@export_range(1.40, 2.20, 0.01) var altura := 1.80
## Altura dos olhos em relação à altura total (média humana ~0,93).
@export_range(0.88, 0.96, 0.005) var fator_olhos := 0.93
## Alcance em pé com um braço (média ~1,33 × altura).
@export var fator_alcance := 1.33
## Impulsão vertical (metros que o centro de massa sobe no salto).
@export_range(0.20, 1.10, 0.01) var impulsao := 0.50

@export_group("Deslocamento")
## Velocidade máxima de corrida para frente (amador ~5–6 m/s em distâncias curtas).
@export var vel_max_frente := 5.5
## Deslocamento lateral/para trás é mais lento.
@export var vel_max_lateral := 3.8
@export var vel_max_tras := 3.2
## Aceleração e frenagem humanas (m/s²).
@export var aceleracao := 4.5
@export var frenagem := 9.0

@export_group("Câmera")
## Balanço leve da cabeça ao correr (0 desliga).
@export_range(0.0, 0.05, 0.001) var balanco_cabeca := 0.015


func altura_olhos() -> float:
	return altura * fator_olhos


func alcance_em_pe() -> float:
	return altura * fator_alcance


## Velocidade vertical inicial para atingir a impulsão (v = √(2·g·h)).
func velocidade_salto(gravidade: float) -> float:
	return sqrt(2.0 * gravidade * impulsao)
