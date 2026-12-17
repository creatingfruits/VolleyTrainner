## Preferências de controle (touch e câmera).
class_name ConfigControles
extends Resource

## Graus de giro por pixel arrastado.
@export_range(0.02, 0.6, 0.01) var sensibilidade := 0.18
@export var inverter_y := false
@export_range(55.0, 100.0, 1.0) var fov := 75.0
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
@export var alcance_extra_ataque_m := 0.3
## Toque e manchete do jogador: alcance extra (m) pelo mesmo motivo (em 1ª pessoa é difícil
## parar exatamente debaixo da bola).
@export var alcance_extra_toque_m := 0.3
@export var alcance_extra_manchete_m := 0.25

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
