## Parâmetros da câmera livre do modo "Assistir" (velocidades, limites e câmeras predefinidas).
class_name ConfigCameraLivre
extends Resource

@export var fov := 72.0
## Velocidade horizontal e vertical (m/s) e giro por pixel arrastado (graus).
@export var velocidade := 7.0
@export var velocidade_vertical := 4.0
@export var sensibilidade := 0.16
## Suavização do movimento e do giro (maior = acompanha mais rápido).
@export var suavizacao_pos := 7.0
@export var suavizacao_giro := 8.0
## Caixa onde a câmera pode ficar (relativa ao centro da quadra) e altura mínima/máxima.
@export var limite_horizontal := Vector2(30.0, 36.0)
@export var altura_min := 0.4
@export var altura_max := 28.0
@export var pitch_max := 85.0

@export_group("Predefinidas")
## Quanto fora da quadra (m) ficam as vistas laterais e as de trás.
@export var recuo_lateral := 4.0
@export var altura_lateral := 3.4
@export var recuo_fundo := 5.0
@export var altura_fundo := 3.2
@export var altura_aerea := 23.0
@export var desloque_aerea := 7.0
## Seguir atleta: distância atrás (m) e altura da câmera.
@export var seguir_atras := 3.6
@export var seguir_altura := 2.3
## Seguir bola: altura mínima e quanto o olhar antecipa a bola (s de velocidade).
@export var antecipar_bola := 0.08
@export var altura_olhar_atleta := 1.2
## Atraso (s) para recomeçar a partida sozinha depois do fim.
@export var pausa_fim_partida := 6.0
