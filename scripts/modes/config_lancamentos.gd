## Parâmetros dos lançamentos de teste do Treino Livre (Etapa 1).
## Valores de nível amador; tudo configurável.
class_name ConfigLancamentos
extends Resource

@export_group("Saque por baixo")
@export var baixo_altura_contato := 0.9
## Altura máxima da parábola (m).
@export var baixo_apice := 5.5

@export_group("Saque flutuante (viagem sem giro)")
@export var flutuante_altura_contato := 2.65
@export var flutuante_vel_min := 14.0
@export var flutuante_vel_max := 17.5

@export_group("Saque viagem (com giro para frente)")
@export var viagem_altura_contato := 3.1
@export var viagem_vel_min := 19.0
@export var viagem_vel_max := 23.0
## Rotações por segundo.
@export var viagem_giro_rps_min := 5.0
@export var viagem_giro_rps_max := 8.0

@export_group("Ataque de teste (da rede)")
@export var ataque_altura_contato := 3.0
@export var ataque_distancia_rede := 1.2
## km/h (amador 50–80).
@export var ataque_kmh_min := 50.0
@export var ataque_kmh_max := 75.0
@export var ataque_giro_rps := 4.0

@export_group("Origem e alvo")
## O sacador fica este tanto atrás da linha de fundo adversária.
@export var recuo_saque := 1.0
@export var faixa_x_origem := 3.5
## Alvo dentro da quadra do jogador (z>0), com folga das linhas.
@export var alvo_z_min := 1.5
@export var alvo_z_max := 8.3
@export var alvo_x_max := 4.0
## Tempo de espera antes do contato (o boneco "prepara" o saque).
@export var tempo_preparacao := 1.2
## Tempo até a bola sumir depois de tocar o chão.
@export var tempo_recolher := 3.0
