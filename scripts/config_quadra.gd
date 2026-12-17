## Medidas oficiais da quadra e da rede (FIVB). Todas em metros.
## Sistema de coordenadas do jogo inteiro:
##   origem = centro da quadra, no chão, embaixo da rede
##   X = largura (linhas laterais em ±largura/2), Y = para cima,
##   Z = comprimento (rede em z=0; lado do jogador em z>0, adversário em z<0).
class_name ConfigQuadra
extends Resource

@export_group("Quadra")
@export var comprimento := 18.0
@export var largura := 9.0
## Distância da linha de ataque até a rede.
@export var linha_ataque := 3.0
@export var espessura_linha := 0.05
## Zona livre (oficial FIVB 5 m nas laterais e 6,5 m no fundo; quadra de rua costuma ter menos).
@export var zona_livre_lateral := 3.0
@export var zona_livre_fundo := 4.0

@export_group("Rede")
## 2,43 m masculino, 2,24 m feminino (altura do bordo superior).
@export var altura_rede := 2.43
@export var faixa_rede := 1.0
@export var comprimento_rede := 9.5
## Antenas: 1,80 m de comprimento, sendo 0,80 m acima da rede; 1 cm de diâmetro, sobre as linhas laterais.
@export var altura_antena_acima := 0.80
@export var diametro_antena := 0.01
## Postes ficam de 0,5 a 1 m fora das linhas laterais.
@export var distancia_postes := 0.75
@export var diametro_poste := 0.10


func meio_comprimento() -> float:
	return comprimento * 0.5


func meia_largura() -> float:
	return largura * 0.5


## Verdadeiro se o ponto (no chão) cai dentro da quadra; as linhas contam como dentro.
func ponto_dentro(p: Vector3, raio_bola := 0.0) -> bool:
	var limite_x := meia_largura() + raio_bola
	var limite_z := meio_comprimento() + raio_bola
	return absf(p.x) <= limite_x and absf(p.z) <= limite_z
