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
