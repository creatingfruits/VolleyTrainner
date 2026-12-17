## Parâmetros do contato com a bola (manchete, toque, ataque, saque, bloqueio, peixinho).
class_name ConfigContato
extends Resource

@export_group("Manchete / recepção / defesa")
## Altura máxima da bola depois da manchete (m). Recepção boa sobe ~4–5 m.
@export var apice_manchete := 4.6
## Erro máximo (m) do alvo com qualidade zero.
@export var erro_manchete := 4.0
## Bola que chega rápida é mais difícil de controlar: erro extra por m/s acima do limite.
@export var limite_vel_controle := 12.0
@export var erro_por_mps := 0.12
## Ficar de lado para o alvo piora a manchete (erro extra no ângulo máximo de 90°).
@export var erro_por_angulo := 1.6

@export_group("Toque / levantamento")
@export var apice_levantamento := 5.0
@export var erro_toque := 2.2
## Duração do contato no toque: perfeito ~0,03 s; ruim chega perto do limite de condução.
@export var duracao_toque_min := 0.03
@export var duracao_toque_max := 0.16

@export_group("Ataque")
## Fração mínima da velocidade máxima com contato ruim.
@export var fracao_vel_ataque_min := 0.55
@export var erro_ataque := 2.5
@export var giro_ataque_rps := 6.0
## Efeitos escolhidos pelo atacante: giro de lado (a bola curva) e giro "para baixo" (mergulha).
@export var giro_ataque_lado_rps := 10.0
@export var giro_ataque_baixo_rps := 12.0
## Força suave deixa o erro de mira neste fator do erro normal (força máxima = 1).
@export_range(0.1, 1.0, 0.05) var erro_forca_minima := 0.55
## Finta: erro de mira (m) com contato zero e quanto o ápice passa da rede (m).
@export var erro_finta := 1.4
@export var apice_finta_extra := 0.9
## Largada (toque de dedos por cima do bloqueio): velocidade (m/s) e ápice extra.
@export var vel_largada := 6.5

## Golpes (saque/ataque) com qualidade acima disso sempre passam a rede (o atleta "garante").
@export_range(0.0, 1.0, 0.01) var qualidade_garante_rede := 0.45

@export_group("Saque")
## Saque antigo dos bots (lancar_saque sem 'tipo'). Os tipos novos (por baixo, flutuante,
## viagem) ficam em data/saque_*.tres (TipoSaque).
@export var vel_lancamento_saque := 5.2
@export var avanco_lancamento_saque := 0.35
@export var erro_saque := 3.0
@export var giro_saque_viagem_rps := 7.0
@export var apice_saque_por_baixo := 6.0

@export_group("Bloqueio")
## Qualidade acima disso: bloqueio "mata" a bola de volta; abaixo: bola espirra no bloqueio.
@export var qualidade_bloqueio_ponto := 0.55
@export var amortecimento_bloqueio := 0.35

@export_group("Peixinho")
@export var apice_peixinho := 3.6
@export var erro_peixinho := 5.0
