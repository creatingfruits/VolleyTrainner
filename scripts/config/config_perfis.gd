## Faixas dos atributos (altura, força, pulo, velocidade, fôlego), efeitos do cansaço e
## ajustes de cada humor dos bots. Valores em data/perfis_padrao.tres.
class_name ConfigPerfis
extends Resource

@export_group("Altura por papel (m)")
@export var altura_levantador := Vector2(1.74, 1.92)
@export var altura_ponta := Vector2(1.78, 2.02)
@export var altura_libero := Vector2(1.64, 1.80)
## Faixa permitida para o jogador escolher.
@export var altura_jogador := Vector2(1.60, 2.10)

@export_group("Efeito dos atributos (0 = mínimo, 1 = máximo)")
## Impulsão dos bots (m) de acordo com o atributo pulo (pontas; levantador e líbero).
@export var impulsao_bot := Vector2(0.55, 0.80)
@export var impulsao_bot_libero := Vector2(0.46, 0.66)
## O jogador tem impulsão própria (1ª pessoa); o atributo pulo multiplica por esta faixa.
@export var fator_impulsao_jogador := Vector2(0.85, 1.15)
## Velocidade: multiplica corrida e aceleração.
@export var fator_velocidade := Vector2(0.88, 1.12)
## Força: multiplica a velocidade máxima do ataque e do saque.
@export var fator_forca := Vector2(0.85, 1.15)
## Fôlego: multiplica o quanto o atleta cansa (fôlego alto = cansa menos).
@export var fator_desgaste := Vector2(1.4, 0.6)
## Visual: largura do corpo pela força (fortes ficam mais largos).
@export var largura_por_forca := Vector2(0.9, 1.2)
## Bots: atributos sorteados nesta faixa (0–1).
@export var faixa_sorteio := Vector2(0.15, 1.0)

@export_group("Cansaço")
## Quanto cansa (0–1) por segundo de rally, por segundo correndo no máximo, por salto e por mergulho.
@export var cansaco_por_s := 0.010
@export var cansaco_corrida_por_s := 0.016
@export var cansaco_por_salto := 0.03
@export var cansaco_por_mergulho := 0.05
## Fração do cansaço que passa entre um rally e outro, e entre sets.
@export_range(0.0, 1.0, 0.01) var recuperacao_ponto := 0.6
@export_range(0.0, 1.0, 0.01) var recuperacao_set := 0.8
## Perda máxima (com cansaço 1) na velocidade, no salto e na força.
@export_range(0.0, 0.6, 0.01) var perda_velocidade := 0.18
@export_range(0.0, 0.6, 0.01) var perda_salto := 0.2
@export_range(0.0, 0.6, 0.01) var perda_forca := 0.15
## A partir deste cansaço aparece o suor e o rosto cansado.
@export_range(0.0, 1.0, 0.01) var cansaco_visivel := 0.35

@export_group("Líbero")
## Todo líbero mergulha em vez de correr quando a sobra de tempo é menor que isto (s).
@export var folga_peixinho_libero := 0.12

@export_group("Humores")
## Ajustes no ConfigBot de cada humor (nome do humor -> {propriedade: valor}). Chave com "*" na
## frente multiplica o valor do nível de dificuldade; sem "*" troca pelo valor dado.
@export var ajustes_humor := {
	"AGRESSIVO": {"chance_segunda": 0.3, "qualidade_minima_segunda": 0.45, "distancia_max_segunda": 2.6,
		"chance_largada_no_ar": 0.45, "chance_atacar_segunda": 0.5, "chance_levantar_pulando": 0.45, "*fator_max_vazio_segunda": 1.5, "apice_segunda": 3.1, "*peso_altura_rapida": 1.6},
	"INSEGURO": {"peso_eficiencia": 3.0, "chance_segunda": 0.0, "*variedade_jogadas": 0.6,
		"*peso_altura_alta": 1.6, "*peso_jogada_tempo": 0.3},
	"TATICO": {"variedade_jogadas": 1.0, "chance_combinacao": 0.6, "chance_isca_no_tempo": 0.5,
		"chance_levantar_enganando": 0.6, "chance_decisao_tardia": 0.6, "peso_jogada_meia": 0.7,
		"peso_jogada_tempo": 0.7, "peso_jogada_chutada": 0.5, "peso_bola_fundo": 0.5, "chance_largada_no_ar": 0.15},
	"VELOZ": {"peso_altura_rapida": 1.6, "peso_altura_alta": 0.1, "peso_jogada_tempo": 0.9,
		"peso_jogada_chutada": 0.6, "chance_levantar_pulando": 0.6, "*apice_rapida": 0.95},
	"CONSERVADOR": {"peso_altura_rapida": 0.1, "peso_altura_alta": 1.6, "variedade_jogadas": 0.15,
		"chance_segunda": 0.0, "peso_jogada_meia": 0.0, "peso_jogada_tempo": 0.0, "peso_jogada_chutada": 0.0},
	"CANHAO": {"peso_forca_forte": 3.0, "peso_forca_suave": 0.0, "peso_forca_media": 0.2, "chance_finta": 0.02,
		"peso_largada": 0.05, "*ataque_kmh": 1.08},
	"MALANDRO": {"chance_finta": 0.35, "peso_largada": 0.6, "peso_explorar_bloqueio": 0.8,
		"chance_golpe_corte": 0.3, "chance_golpe_meia": 0.2, "disfarce_sinais": 0.7, "chance_efeito_lado": 0.3},
	"FRIO": {"peso_forca_media": 2.0, "peso_forca_forte": 0.6, "margem_linhas_ataque": 1.2,
		"*erro_leitura": 0.8, "peso_diagonal": 1.5},
	"VOADOR": {"usar_peixinho": true, "folga_prefere_peixinho": 0.3, "altura_max_peixinho": 1.0, "bonus_custo_peixinho": 0.35, "*tempo_mergulho": 0.8},
	"LEITOR": {"*erro_leitura": 0.6, "peso_leitura_sinal": 0.95, "*tempo_reacao": 0.85},
}
