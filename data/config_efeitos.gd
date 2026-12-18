## Parâmetros dos efeitos visuais baratos do cenário: sombras dos atletas, poeira, balanço da rede,
## torcida, halos dos postes e estrelas. Tudo calculado com poucos nós (nenhum custo por partícula na GPU).
class_name ConfigEfeitos
extends Resource

@export_group("Sombra dos atletas")
## Raio (m) da sombra mole no chão, a cor e a opacidade máxima.
@export var raio_sombra := 0.55
@export var cor_sombra := Color("0d1222")
@export_range(0.0, 1.0, 0.05) var opacidade_sombra := 0.5
## Altura (m) em que a sombra some quase por completo (no pulo ela encolhe e clareia).
@export var altura_sumir_sombra := 2.2
@export var altura_sombra_chao := 0.02

@export_group("Poeira")
## Quantos puffs podem existir ao mesmo tempo (reaproveitados em fila).
@export var puffs_max := 12
## Passos só soltam poeira acima desta velocidade (m/s) e a cada tantos metros andados.
@export var vel_min_passo := 2.6
@export var metros_por_passo := 1.7
@export var particulas_passo := 4
@export var particulas_pouso := 9
@export var particulas_salto := 5
@export var duracao_poeira := 0.6
@export var tamanho_poeira := 0.22
@export var cor_poeira := Color(0.78, 0.8, 0.9, 0.4)
@export var vel_poeira := 0.9
@export var subida_poeira := 0.5
## Desenho de cada grão: raio do miolo e do aro (fração do raio) e resolução da textura (px).
@export_range(0.0, 1.0, 0.05) var miolo_poeira := 0.5
@export_range(0.0, 1.0, 0.05) var aro_poeira := 0.85
@export var resolucao_poeira := 16
## Mergulho: partículas na chegada ao chão e quanto à frente (m) do corpo ela levanta.
@export var particulas_mergulho := 12
@export var avanco_poeira_mergulho := 0.9
## Quique da bola: partículas no máximo, velocidade vertical (m/s) mínima e a que dá o máximo.
@export var particulas_quique := 8
@export var vel_min_quique := 2.5
@export var vel_quique_cheio := 12.0

@export_group("Rede")
## Deslocamento máximo (m), quanto demora a parar (s), frequência (Hz) e alcance (m) do balanço.
@export var balanco_amplitude := 0.14
@export var balanco_duracao := 1.1
@export var balanco_frequencia := 9.0
@export var balanco_alcance := 2.4
@export var vel_min_toque_rede := 1.2
## Divisões da malha da rede (para poder dobrar).
@export var rede_divisoes := Vector2i(32, 4)

@export_group("Torcida")
@export var fileiras_torcida := 2
@export var torcedores_por_fileira := 26
@export var afastamento_torcida := 7.0
@export var degrau_torcida := 0.55
@export var altura_torcedor := 1.5
@export var cores_torcida: PackedColorArray = PackedColorArray([Color("1b2036"), Color("232a45"),
	Color("2b2438"), Color("1d2c3c"), Color("30283f")])
## Balanço (m) e velocidade (rad/s) dos torcedores.
@export var balanco_torcida := 0.05
@export var vel_balanco_torcida := 2.6

@export_group("Halos dos postes")
@export var tamanho_halo := 2.2
@export var cor_halo := Color(0.82, 0.9, 1.0, 0.32)

@export_group("Feixes de luz dos postes")
## Cone de luz aditivo embaixo de cada lâmpada (1 malha para todos = 1 draw call).
@export var feixes_luz := true
@export var cor_feixe := Color(0.8, 0.88, 1.0, 0.16)
## Raio (m) do feixe no chão, lados do cone e quanto o pé do feixe vai em direção à quadra (0–1).
@export var raio_feixe_chao := 2.0
@export var lados_feixe := 10
@export_range(0.0, 1.0, 0.05) var inclinacao_feixe := 0.2
## Poeirinha brilhando dentro do feixe.
@export var brilho_poeira_feixe := 0.7

@export_group("Céu")
## Estrelas: fração das células do céu com estrela, tamanho da célula (maior = mais estrelas) e brilho.
@export_range(0.0, 0.5, 0.005) var densidade_estrelas := 0.06
@export var escala_estrelas := 46.0
@export var brilho_estrelas := 0.95
@export var cor_estrela := Color(0.9, 0.93, 1.0)
## Névoa/vinheta final (escurece as bordas da tela; 0 desliga).
@export_range(0.0, 1.0, 0.05) var vinheta := 0.38
