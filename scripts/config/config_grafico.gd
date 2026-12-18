## Ajustes do visual pixelado.
class_name ConfigGrafico
extends Resource

## A cena 3D é desenhada em 1/fator da resolução da tela e ampliada sem suavizar.
@export_range(1, 6) var fator_resolucao := 3
## Níveis de cor por canal (posterização). Mais níveis = mais suave.
@export_range(3, 32) var niveis_cor := 10
@export var dithering := true
@export_range(0.0, 1.5, 0.05) var forca_dither := 0.6
@export_range(0.0, 1.5, 0.05) var saturacao := 0.85
## Tingimento frio final ("hora azul").
@export var tinta := Color(0.95, 0.97, 1.04)
@export var mostrar_fps := false
## Escurecimento das bordas da tela (vinheta). 0 desliga.
@export_range(0.0, 1.0, 0.05) var vinheta := 0.35
