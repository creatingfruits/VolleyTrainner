## Aparência de um atleta (só visual). As medidas do corpo vêm de ConfigAtleta.
class_name AparenciaAtleta
extends Resource

@export var numero := 7
@export var cor_camiseta := Color("2c3a5e")
@export var cor_detalhe := Color("d9b45a")
@export var cor_short := Color("1d2440")
@export var cor_meia := Color("e8ebf2")
@export var cor_tenis := Color("3a3f4f")
@export var cor_pele := Color("c99a7c")
@export var cor_cabelo := Color("2a2220")
## 0 = curto, 1 = espetado, 2 = cacheado, 3 = rabo de cavalo, 4 = careca/raspado (o visual decide a forma).
@export_range(0, 4) var estilo_cabelo := 0
@export var joelheiras := true
@export var meias_longas := false
## Faixa na cabeça na cor do humor (alfa 0 = sem faixa).
@export var cor_faixa := Color(0, 0, 0, 0)
## Largura do corpo (1 = normal; os fortes ficam mais largos).
@export_range(0.8, 1.3, 0.01) var largura := 1.0
## Humor do atleta (PerfilAtleta.HUMORES): muda a cara de "descanso" do rosto.
@export var humor := &""
