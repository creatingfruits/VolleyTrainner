## Preferências de controle (touch e câmera).
class_name ConfigControles
extends Resource

## Graus de giro por pixel arrastado.
@export_range(0.02, 0.6, 0.01) var sensibilidade := 0.18
@export var inverter_y := false
## Campo de visão (graus). 90 deixa ver a bola e a rede juntas no salto.
@export_range(55.0, 110.0, 1.0) var fov := 90.0
## Canhoto: joystick à direita e botões à esquerda.
@export var canhoto := false
@export_range(0.6, 1.6, 0.05) var tamanho_botoes := 1.0
@export_range(0.2, 1.0, 0.05) var opacidade_botoes := 0.7
## Raio do joystick em pixels de interface (antes da escala).
@export var raio_joystick := 110.0
## Zona morta do joystick (0–1).
@export var zona_morta := 0.12

@export_group("Ataque")
## Câmera lenta no ar durante o ataque (para mirar). 1 = desligada.
@export_range(0.2, 1.0, 0.05) var camera_lenta := 0.35
## Rapidez da entrada/saída da câmera lenta (fração por segundo real).
@export var transicao_camera_lenta := 6.0
## Qualidade a partir da qual a batida armada sai na hora (sem esperar o melhor ponto).
@export_range(0.5, 1.0, 0.01) var qualidade_disparo_imediato := 0.95
## Manchete/toque "armados": quanto tempo (s) o botão fica valendo esperando a bola chegar ao melhor ponto.
@export var janela_armada_s := 1.6
## Cortada do jogador: quanto o braço ainda estica (m) além do alcance normal para pegar
## uma bola que passa um pouco longe da mão (a qualidade cai na ponta do alcance).
@export var alcance_extra_ataque_m := 0.6
## Toque e manchete do jogador: alcance extra (m) pelo mesmo motivo (em 1ª pessoa é difícil
## parar exatamente debaixo da bola).
@export var alcance_extra_toque_m := 0.5
@export var alcance_extra_manchete_m := 0.4
## A batida/toque acontece mais à frente do corpo (m a mais): a bola fica sempre na frente de quem joga.
@export var avanco_contato_ataque_m := 0.35
@export var avanco_contato_toque_m := 0.2
## Câmera lenta (fração do tempo) enquanto toque/manchete estão armados e a bola chega: dá tempo de mirar.
@export_range(0.2, 1.0, 0.05) var camera_lenta_toque := 0.6

@export_group("Assistência")
## Ímã de posição: com toque/manchete armados, o corpo é puxado para onde a bola vai chegar.
## Só age dentro deste raio (m) e nesta velocidade (m/s); o jogador ainda decide quando e como bater.
@export var ima_raio_m := 1.8
@export var ima_velocidade := 3.2
## A bola é desenhada maior que a real (só o visual): fator fixo e crescimento por metro de distância.
@export var escala_visual_bola := 1.35
@export var escala_bola_por_metro := 0.035
@export var escala_bola_max := 2.4

@export_group("Impacto")
## Pausa de impacto (hit-stop): na cortada forte e no bloqueio de ponto o jogo quase congela
## por este tempo real (s), para a batida ter peso. 0 desliga.
@export var pausa_impacto_s := 0.07
## Velocidade do tempo durante a pausa de impacto (0 = congela).
@export_range(0.0, 1.0, 0.01) var escala_pausa_impacto := 0.08

@export_group("Pedir a bola")
## Atacante correndo para a rede (m/s na direção dela) depois do 1º toque do time pede a bola
## sozinho ("BOLA!"), como no vôlei de verdade. false = só pelo botão.
@export var pedido_bola_automatico := true
@export var vel_pedido_bola := 1.6
## Mais perto da rede que isto (m) não precisa correr: só o botão pede.
@export var dist_rede_pedido_m := 1.2

@export_group("Levantamento")
## Altura máxima da bola (m) em cada opção: rápida, média, alta.
@export var apices_levantamento: Array[float] = [3.9, 4.5, 5.4]
## Folga mínima (m) do ápice acima do ponto de contato.
@export var folga_apice := 0.5
## Bola de segunda: ápice (m) acima da fita da rede (baixa e rápida, difícil de defender).
@export var folga_bola_de_segunda := 0.5

@export_group("Saque")
## Tempo (s) para a barra de força do saque encher de 0 a 100%.
@export var tempo_barra_saque := 1.3
