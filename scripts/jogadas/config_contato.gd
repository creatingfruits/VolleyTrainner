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
@export var erro_toque := 1.6
## O levantamento nunca é mirado mais perto da rede que isso (m): o erro não manda a bola por cima.
@export var dist_min_rede_levantamento := 0.45
## Duração do contato no toque: perfeito ~0,03 s; ruim chega perto do limite de condução.
@export var duracao_toque_min := 0.03
@export var duracao_toque_max := 0.16

@export_group("Ataque")
## Fração mínima da velocidade máxima com contato ruim.
@export var fracao_vel_ataque_min := 0.72
## Erro de mira (m) da cortada com contato zero (o contato perfeito erra quase nada).
@export var erro_ataque := 1.4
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

@export_group("Golpes de ataque")
## CORTE (golpe de punho em ângulo fechado): fração da velocidade, distância máxima da rede (m)
## onde a bola cai e giro (rps).
@export var fracao_vel_corte := 0.78
@export var dist_max_corte := 3.4
@export var giro_corte_rps := 10.0
## MEIA (roll shot): fração da velocidade e giro para frente (rps): passa alto e mergulha no fundo.
@export var fracao_vel_meia := 0.5
@export var giro_meia_rps := 14.0
@export var dist_min_meia := 4.5
## EXPLORAR: erro (m) do ponto de passagem na mão do bloqueio com contato zero.
@export var erro_explorar := 0.35
## EXPLORAR sem bloqueio no ar: vira paralela forte a esta distância (m) da lateral.
@export var margem_paralela_explorar := 0.6

@export_group("Bloqueio explorado (bola na mão e fora)")
## Chance de a bola espirrar para fora quando o atacante explora de propósito
## (base + bônus × qualidade do ataque − redução × qualidade do bloqueio).
@export_range(0.0, 1.0, 0.01) var chance_explorar_base := 0.4
@export_range(0.0, 1.0, 0.01) var chance_explorar_bonus := 0.35
@export_range(0.0, 1.0, 0.01) var chance_explorar_reducao := 0.3
## Bola na ponta da mão (borda da área do bloqueio, 0–1) sem querer: chance de escapar também.
@export_range(0.0, 1.0, 0.01) var borda_mao_escapa := 0.8
@export_range(0.0, 1.0, 0.01) var chance_escapa_borda := 0.3
## Bola explorada: fração da velocidade que continua, subida (m/s) e saída lateral (m/s).
@export var fracao_vel_explorada := 0.55
@export var subida_explorada := 3.2
@export var saida_lateral_explorada := 5.0

@export_group("Área de contato do corpo (hitbox)")
## Bloqueio passivo: no ar perto da rede, a bola que bate nas mãos levantadas desvia mesmo sem
## apertar o botão na hora. Meia largura das mãos (m) e altura das mãos abaixo do alcance (m).
@export var meia_largura_maos := 0.38
@export var altura_bracos := 0.5
## Bloqueio com o botão: folga (m) da bola + dedos em volta da "parede" das mãos e profundidade
## (m, para frente/trás das mãos) em que a bola ainda é tocada.
@export var folga_mao_bloqueio_m := 0.14
@export var profundidade_maos_bloqueio_m := 0.4
@export var dist_rede_bloqueio_passivo := 1.0
## Qualidade máxima do bloqueio passivo (sem tempo certo o bloqueio é pior).
@export_range(0.0, 1.0, 0.01) var qualidade_bloqueio_passivo := 0.7
## Bola no corpo: só bola forte (m/s) que vem na direção do atleta; raio do tronco (m).
@export var vel_min_bola_corpo := 13.0
@export var raio_tronco := 0.24
## Bola no corpo: quanto da velocidade volta e a subida extra (m/s).
@export var amortecimento_corpo := 0.15
@export var subida_corpo := 4.5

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
@export var apice_peixinho := 4.4
@export var erro_peixinho := 1.6
## Peixinho: a bola salva cai no máximo a esta distância (m) de onde foi tocada.
@export var dist_max_peixinho_m := 2.0
