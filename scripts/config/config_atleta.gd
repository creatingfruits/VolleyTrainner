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
@export var vel_max_frente := 6.0
## Deslocamento lateral (passo cruzado/shuffle) e para trás é mais lento.
@export var vel_max_lateral := 4.2
@export var vel_max_tras := 3.6
## Aceleração e frenagem nos primeiros passos de um atleta (m/s²).
## Saídas curtas no vôlei: ~6–8 m/s²; frenagem é mais forte que a aceleração.
@export var aceleracao := 7.5
@export var frenagem := 14.0
## Agachado carregando o salto o atleta quase não anda.
@export var fator_vel_carregando := 0.35

@export_group("Salto")
## Segurar o botão carrega o salto até este tempo (s).
@export var tempo_carga_max := 0.40
## Um toque rápido no botão dá esta fração da impulsão máxima.
@export_range(0.3, 1.0, 0.01) var carga_minima := 0.55
## Passada: correr antes de saltar soma até esta fração na impulsão (salto de ataque).
@export_range(0.0, 0.5, 0.01) var bonus_passada := 0.22
## Quanto da velocidade horizontal continua no ar (o "voo" da passada).
@export_range(0.0, 1.0, 0.01) var conserva_horizontal_salto := 0.45

@export_group("Peixinho")
## Velocidade do mergulho (m/s) e altura do pulo baixo.
@export var vel_peixinho := 4.5
@export var subida_peixinho := 1.6
## Alcance extra dos braços esticados no mergulho (m).
@export var alcance_extra_peixinho := 0.9
## Tempo deitado/levantando depois do mergulho (s).
@export var tempo_levantar := 0.85

@export_group("Técnica")
## 0–1: quanto o contato erra pouco (afeta a dispersão da bola).
@export_range(0.0, 1.0, 0.01) var tecnica := 0.75
## Velocidade de ataque máxima com contato perfeito (km/h).
@export var ataque_kmh_max := 80.0
@export var saque_kmh_max := 62.0
@export var destro := true

@export_group("Câmera")
## Balanço leve da cabeça ao correr (0 desliga).
@export_range(0.0, 0.05, 0.001) var balanco_cabeca := 0.024
## Ao aterrissar a cabeça afunda este tanto (m) e volta (amortecimento das pernas).
@export_range(0.0, 0.2, 0.005) var mergulho_aterrissagem := 0.08
## Inclinação lateral da cabeça (graus) ao correr de lado, na velocidade lateral máxima.
@export_range(0.0, 6.0, 0.1) var inclinacao_lateral := 2.0


func altura_olhos() -> float:
	return altura * fator_olhos


func alcance_em_pe() -> float:
	return altura * fator_alcance


## Velocidade vertical inicial para atingir a impulsão (v = √(2·g·h)).
func velocidade_salto(gravidade: float) -> float:
	return sqrt(2.0 * gravidade * impulsao)
